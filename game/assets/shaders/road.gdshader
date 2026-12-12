shader_type spatial;
// Scanned asphalt (albedo / normal / roughness, CC0 Poly Haven "asphalt_02") + painted lines.
// UV.x = lateral metres from the centre line, UV.y = metres along the road.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dapple : filter_linear_mipmap, repeat_enable;
uniform float half_width = 3.5;
uniform float shade_strength = 0.0;     // baked leaf-shadow fallback when real-time shadows are off
uniform float tile = 0.2;               // 1 / metres per texture repeat
uniform vec3 albedo_tint = vec3(1.0);
uniform vec3 centre_color = vec3(0.86, 0.5, 0.08);
uniform bool golden_hour = false;
uniform bool night_markings = false;
uniform float packed_snow = 0.0;
uniform float rough_scale = 1.0;         // < 1 = damp, glossy road (city)
uniform float centre_dash = 0.0;        // 1 = dashed centre line (city), 0 = solid
uniform float centre_line = 1.0;        // 0 = no centre line (race circuit)
uniform float paint = 1.0;              // 0 = unmarked road (gravel rally stage)
uniform float puddles = 0.0;            // 0..1 share of the surface holding standing water (wet city street)
varying vec3 wp;
void vertex() {
	wp = VERTEX;
}
void fragment() {
	float x = UV.x;
	vec2 uv = UV * tile;
	// Break up visible repetition: blend a second, differently scaled/offset sample by a slow mask.
	vec2 uv2 = UV * tile * 0.61 + vec2(0.37, 0.19);
	float pick = smoothstep(0.35, 0.65, texture(dapple, wp.xz * 0.006 + vec2(0.5, 0.2)).r);
	vec3 tex = mix(texture(albedo_tex, uv).rgb, texture(albedo_tex, uv2).rgb, pick);
	float broad = texture(albedo_tex, UV * 0.017).g;
	vec3 col = tex * albedo_tint * (0.62 + 0.5 * broad);
	float lane = 1.0 - smoothstep(0.3, 1.0, abs(abs(x) - 1.7));
	col *= 1.0 - mix(0.13, 0.23, packed_snow) * lane;                                        // rubbered-in tyre lanes
	// Dust and old oil collect where nobody drives: along both edges and in a faint strip mid-lane.
	float verge = smoothstep(half_width - 1.15, half_width - 0.1, abs(x));
	float grit = texture(dapple, wp.xz * 0.05 + vec2(0.61, 0.27)).r;
	col = mix(col, col * vec3(0.74, 0.71, 0.66), verge * (0.45 + 0.4 * grit));
	float wear = 0.64 + 0.95 * tex.g;                                  // paint wears where the stone shows
	// Filter both stripes in pixel space. Fixed-width edges crawl as the horizon approaches.
	float aa = clamp(0.55 * fwidth(x), 0.018, 0.24);
	float edge = (1.0 - smoothstep(0.085 - aa, 0.085 + aa, abs(abs(x) - (half_width - 0.28)))) * clamp(wear, 0.0, 1.0);
	float end_aa = clamp(fwidth(UV.y) / 18.0, 0.002, 0.25);
	float dash = mix(1.0, 1.0 - smoothstep(0.2 - end_aa, 0.2 + end_aa, abs(fract(UV.y / 9.0 + 0.3) - 0.5)), centre_dash);
	float centre = (1.0 - smoothstep(0.09 - aa, 0.09 + aa, abs(x))) * clamp(wear, 0.0, 1.0) * dash * paint * centre_line;
	edge *= paint;
	col = mix(col, vec3(0.84, 0.84, 0.79), edge * 0.94);
	col = mix(col, centre_color, centre * 0.9);
	col *= 1.0 - texture(dapple, wp.xz * 0.03).r * shade_strength;
	ALBEDO = col;
	if (night_markings) {
		// The glass beads in the paint return a soft highlight towards the driver.
		// Fade beyond headlamp range and preserve worn stripes and unmarked gravel.
		float range_m = length(VERTEX);
		float bounce = smoothstep(7.0, 22.0, range_m) * (1.0 - smoothstep(48.0, 92.0, range_m));
		EMISSION = (vec3(0.28, 0.27, 0.24) * edge + centre_color * 0.12 * centre) * bounce;
	}
	NORMAL_MAP = mix(texture(normal_tex, uv).rgb, texture(normal_tex, uv2).rgb, pick);
	// Fine aggregate still reads near the tyres. At a grazing angle soften it before it sparkles.
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float grain = mix(0.15, 0.68, smoothstep(0.06, 0.45, facing)) * (1.0 - 0.35 * packed_snow);
	NORMAL_MAP_DEPTH = grain;
	ROUGHNESS = clamp(mix(texture(rough_tex, uv).r, texture(rough_tex, uv2).r, pick) * 0.95 + 0.25 * max(edge, centre), 0.0, 1.0);
	ROUGHNESS *= rough_scale;
	// Worn asphalt shines at a low angle (the bright band you see down a sunlit road); the dusty
	// verge stays dull.
	float graze = pow(1.0 - facing, 3.0);
	ROUGHNESS = max(0.23, ROUGHNESS * (1.0 - 0.2 * graze * (0.4 + 0.6 * lane) * (1.0 - verge)));
	SPECULAR = 0.45;
	if (golden_hour) {
		// Low sun glances off the worn lanes. The direct highlight follows actual tree shadows.
		float polished = graze * (0.52 + 0.48 * lane) * (1.0 - verge) * paint;
		ROUGHNESS = mix(ROUGHNESS, 0.35, polished);
		NORMAL_MAP_DEPTH *= 1.0 - 0.32 * polished;
		SPECULAR += 0.18 * polished;
	}
	if (puddles > 0.0) {
		// Standing water collects in the wheel ruts and low patches: mirror-smooth, darker, and the
		// asphalt grain disappears under it so the sky and shop lights reflect cleanly.
		float low = texture(dapple, wp.xz * 0.021 + vec2(0.13, 0.71)).r * 0.65 + texture(dapple, wp.xz * 0.006).r * 0.35;
		float water = smoothstep(1.0 - puddles, 1.0 - puddles + 0.12, low + 0.1 * lane) * (1.0 - max(edge, centre));
		// damp rim around each puddle: darker, half-glossy asphalt
		float damp = smoothstep(1.0 - puddles - 0.16, 1.0 - puddles + 0.02, low + 0.1 * lane) * (1.0 - water) * (1.0 - max(edge, centre));
		ALBEDO = mix(ALBEDO, ALBEDO * 0.83, damp);
		ROUGHNESS = mix(ROUGHNESS, max(0.18, ROUGHNESS * 0.72), damp);
		// Water is a dielectric. Keep the road visible under it even with a dark reflection sky.
		ALBEDO *= 1.0 - 0.36 * water;
		ROUGHNESS = mix(ROUGHNESS, 0.13, water);
		NORMAL_MAP_DEPTH = mix(grain, 0.08, water);
		SPECULAR = mix(0.45, 0.58, water);
	}
}
