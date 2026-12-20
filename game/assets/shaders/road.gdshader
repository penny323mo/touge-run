shader_type spatial;
#include "tunnel_light.gdshaderinc"
// Scanned asphalt (albedo / normal / roughness, CC0 Poly Haven "asphalt_02") + painted lines.
// UV.x = lateral metres from the centre line, UV.y = metres along the road.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dapple : filter_linear_mipmap, repeat_enable;
uniform float half_width = 3.5;
uniform float rail_offset = 4.35;
uniform float post_spacing = 4.0;
uniform float post_origin = 0.0;
uniform bool solid_wall = false;
uniform float rail_cast = 0.0;
varying vec2 light_slope;
uniform sampler2D crown_map : filter_linear_mipmap, repeat_disable;
uniform vec3 crown_uv = vec3(0.0);  // world XZ origin, then inverse size in metres
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform float shade_strength = 0.0;     // baked leaf-shadow fallback when real-time shadows are off
uniform float tile = 0.2;               // 1 / metres per texture repeat
uniform vec3 albedo_tint = vec3(1.0);
uniform vec3 centre_color = vec3(0.86, 0.5, 0.08);
uniform bool golden_hour = false;
uniform float twilight = 0.0;
uniform bool night_markings = false;
uniform float packed_snow = 0.0;
uniform float rough_scale = 1.0;         // < 1 = damp, glossy road (city)
uniform float centre_dash = 0.0;        // 1 = dashed centre line (city), 0 = solid
uniform float centre_line = 1.0;        // 0 = no centre line (race circuit)
uniform float paint = 1.0;              // 0 = unmarked road (gravel rally stage)
uniform sampler2D shop_lights : filter_linear, repeat_disable;
uniform vec2 street = vec2(0.0);   // wall setback, inverse length of the light strip
uniform float puddles = 0.0;            // 0..1 share of the surface holding standing water (wet city street)
// WetLighting supplies the same nearby lamp heads to asphalt and clear coat.
uniform vec3 lamp_positions[8];
uniform int lamp_count = 0;
uniform vec3 lamp_colour = vec3(1.0);
uniform float cloud_shadow = 0.0;
uniform bool raining = false;
uniform bool rain_detail = true;
uniform vec3 tail_left;
uniform vec3 tail_right;
uniform bool braking = false;
varying vec3 wp;
// Distance around the lap, remaining preview, speed warning, opacity.
uniform vec4 guide = vec4(0.0);
uniform float guide_lap = 0.0;
varying vec2 line_sample;

// Reflect an area light in the local road plane. Cross-slope roughness gives
// the ribbon its width, longitudinal roughness stretches it towards the eye.
float glint(vec3 delta, vec3 n, vec3 tangent, vec3 side, float slope, float ripple, float width, float scatter) {
	float along = dot(delta, tangent);
	float across = dot(delta, side);
	float height = dot(delta, n);
	float spread = width + max(along, 0.0) * 0.014;
	float dx = (across + ripple * spread) / spread;
	float dy = (height - along * slope) / scatter;
	float spec = 1.0 / (1.0 + dx * dx);
	return spec * spec * smoothstep(-0.15, width, along) * smoothstep(0.0, 0.45, height) / (1.0 + dy * dy);
}
void vertex() {
	wp = VERTEX;
	// Project a vertical metre onto this particular road plane. Normal,
	// tangent and track distance come from the same samples as the rails.
	vec3 along = cross(NORMAL, TANGENT);
	light_slope = vec2(dot(TANGENT, to_sun), dot(along, to_sun)) / max(0.13, dot(NORMAL, to_sun));
	line_sample = vec2((COLOR.r - 0.5) * 4.0, COLOR.g);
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
	float gutter = smoothstep(half_width - 0.018, half_width + 0.018, abs(x));
	float verge = smoothstep(half_width - 1.15, half_width - 0.1, abs(x));
	float grit = texture(dapple, wp.xz * 0.05 + vec2(0.61, 0.27)).r;
	col = mix(col, col * vec3(0.74, 0.71, 0.66), verge * (0.45 + 0.4 * grit));
	// Aggregate in the two polished wheel paths, broken by the albedo.
	float tracks = 1.0 - smoothstep(0.06, 0.49, abs(abs(abs(x) - 1.74) - 0.72));
	tracks *= (0.43 + 0.57 * grit) * (1.0 - packed_snow);
	col *= 1.0 - 0.115 * tracks;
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
	// The gutter is continuous in track metres. Cast the same shadow over
	// both surfaces so a guard rail never looks pasted on the verge.
	float seam = abs(mod(UV.y - post_origin + 0.5 * post_spacing, post_spacing) - 0.5 * post_spacing);
	float joint = 1.0 - smoothstep(0.012, 0.034 + min(0.21, end_aa * 10.0), seam);
	float near_detail = 1.0 - smoothstep(0.012, 0.055, end_aa);
	float lip = abs(abs(x) - half_width - 0.045);
	float drain = 1.0 - smoothstep(0.006, 0.052 + aa * 0.75, lip);
	float rail_dist = abs(abs(x) - rail_offset);
	float contact = 1.0 - smoothstep(0.0, solid_wall ? 0.35 : 0.20, rail_dist);
	float post = 1.0 - smoothstep(0.025, 0.24 + aa, length(vec2(rail_dist, seam)));
	vec3 slab = albedo_tint * (0.155 + 0.53 * tex.g + 0.058 * grit) * vec3(0.97, 0.94, 0.89);
	slab *= mix(vec3(1.0), vec3(0.76, 0.8, 0.87), UV2.x);
	slab *= 1.0 - 0.25 * joint * near_detail - 0.51 * drain - 0.20 * contact - 0.38 * post;
	col = mix(col, slab, gutter * paint);
	float shade = texture(dapple, wp.xz * 0.03).r;
	if (crown_uv.z > 0.0 && shade_strength > 0.0) {
		vec2 hit = wp.xz + to_sun.xz * (7.5 / max(to_sun.y, 0.24));
		float cover = texture(crown_map, (hit - crown_uv.xy) * crown_uv.z).r;
		shade = smoothstep(0.045, 0.72, cover) * (0.86 + 0.96 * smoothstep(0.15, 0.75, shade));
	}
	float shade_amount = shade * shade_strength;
	if (rail_cast > 0.0) {
		// The 0.40–0.73 m W beam has an open lower section, interrupted
		// only by its posts. Concrete barriers cast a solid shadow.
		float across = abs(light_slope.x);
		float dist = rail_offset - sign(light_slope.x) * x;
		float penumbra = aa + 0.027 + 0.012 * across;
		float high = (solid_wall ? 0.85 : 0.73) * across;
		float low = solid_wall ? 0.0 : 0.40 * across;
		float strip = smoothstep(low - penumbra, low + penumbra, dist)
			* (1.0 - smoothstep(high - penumbra, high + penumbra, dist));
		float h = (dist + 0.08) / max(0.09, across);
		float at = UV.y - post_origin + light_slope.y * h;
		float spacing = abs(mod(at + 0.5 * post_spacing, post_spacing) - 0.5 * post_spacing);
		float rod = (1.0 - smoothstep(0.025, 0.095 + aa, spacing)) * near_detail;
		rod *= smoothstep(-0.04, 0.04, h) * (1.0 - smoothstep(0.66, 0.8, h));
		float rail = max(strip, solid_wall ? 0.0 : rod) * smoothstep(0.02, 0.21, across);
		shade_amount = max(shade_amount, rail * rail_cast);
	}
	shade_amount *= 1.0 - UV2.x;
	col *= 1.0 - vec3(1.08, 0.94, 0.68) * shade_amount;
	// Road and bank share a world-space cloud layer, independent of the chase camera.
	if (cloud_shadow > 0.0) {
		float cloud = texture(dapple, wp.xz * 0.0038 + TIME * vec2(0.002, -0.001)).r;
		col *= 1.0 - vec3(1.0, 0.91, 0.74) * smoothstep(0.34, 0.68, cloud) * cloud_shadow;
	}
	ALBEDO = col;
	EMISSION = vec3(0.0);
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
	// Soft sky return at grazing angles, limited to the smoother aggregate.
	float polish = graze * (0.34 + 0.66 * tracks) * (1.0 - verge) * paint;
	ROUGHNESS = max(0.23, ROUGHNESS - 0.065 * polish + 0.13 * gutter);
	float sky_return = polish * rail_cast * (1.0 - UV2.x) * max(0.0, 1.0 - 1.65 * shade_amount);
	EMISSION += mix(vec3(0.105, 0.15, 0.23), vec3(0.21, 0.105, 0.09), twilight) * sky_return;
	if (golden_hour) {
		// Low sun glances off the worn lanes. The direct highlight follows actual tree shadows.
		float polished = graze * (0.52 + 0.48 * lane) * (1.0 - verge) * paint;
		ROUGHNESS = mix(ROUGHNESS, 0.35, polished);
		NORMAL_MAP_DEPTH *= 1.0 - 0.32 * polished;
		SPECULAR += 0.18 * polished;
	}
	if (puddles > 0.0) {
		float outside = (1.0 - UV2.x) * (1.0 - 0.83 * gutter);
		ROUGHNESS = mix(ROUGHNESS, max(0.64, ROUGHNESS), UV2.x);
		// Standing water collects in the wheel ruts and low patches: mirror-smooth, darker, and the
		// asphalt grain disappears under it so the sky and shop lights reflect cleanly.
		float low = texture(dapple, wp.xz * 0.021 + vec2(0.13, 0.71)).r * 0.65 + texture(dapple, wp.xz * 0.006).r * 0.35;
		float water = smoothstep(1.0 - puddles, 1.0 - puddles + 0.12, low + 0.1 * lane) * (1.0 - max(edge, centre));
		water *= outside;
		// damp rim around each puddle: darker, half-glossy asphalt
		float damp = smoothstep(1.0 - puddles - 0.16, 1.0 - puddles + 0.02, low + 0.1 * lane) * (1.0 - water) * (1.0 - max(edge, centre));
		damp *= outside;
		ALBEDO = mix(ALBEDO, ALBEDO * 0.83, damp);
		ROUGHNESS = mix(ROUGHNESS, max(0.18, ROUGHNESS * 0.72), damp);
		// Water is a dielectric. Keep the road visible under it even with a dark reflection sky.
		ALBEDO *= 1.0 - 0.36 * water;
		ROUGHNESS = mix(ROUGHNESS, 0.13, water);
		NORMAL_MAP_DEPTH = mix(grain, 0.08, water);
		SPECULAR = mix(0.45, 0.58, water);
		// A broad sky band and broken, narrower lights share the same water mask.
		// No screen copy, extra shadow maps or per-lamp geometry passes on WebGL.
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 eye = CAMERA_POSITION_WORLD - wp;
		vec3 flat_eye = eye - n * dot(n, eye);
		float horizontal = max(length(flat_eye), 0.01);
		vec3 tangent = -flat_eye / horizontal;
		vec3 side = cross(n, tangent);
		float slope = max(0.015, dot(n, eye) / horizontal);
		float wet = outside * (raining ? 0.42 : 0.12) + 0.24 * damp + 0.65 * water;
		float ripple = (NORMAL_MAP.x - 0.5) * 2.4;
		// The coarse grain breaks the edge of a puddle without moving the
		// reflected source or sampling an extra normal map.
		float sparkle = (0.59 + 0.68 * grit) * mix(0.7, 1.14, smoothstep(0.12, 0.58, tex.g));
		if (rain_detail && raining) {
			float drops = texture(dapple, wp.xz * vec2(0.32, 0.57) + TIME * vec2(0.017, -0.023)).r;
			ripple += (drops - 0.5) * 1.05;
			sparkle *= 0.56 + 0.85 * drops;
		}
		float film = wet * sparkle * (1.0 - 0.72 * max(edge, centre));
		vec3 sky = night_markings ? vec3(0.13, 0.23, 0.49) : vec3(0.26, 0.35, 0.49);
		float solar = max(dot(tangent, to_sun), 0.0);
		vec3 sunset = mix(vec3(0.34, 0.25, 0.44), vec3(1.0, 0.46, 0.18), solar * solar);
		sky = mix(sky, sunset, twilight);
		float glaze = mix(graze, 0.16 + 0.84 * graze, water);
		EMISSION += sky * glaze * film;
		// Project the reflected view onto the local street walls. Near the
		// verge the ray sees signs, further in it sees upper floors and sky.
		if (street.x > 0.0 && rain_detail && (night_markings || twilight > 0.0)) {
			vec3 right = normalize((INV_VIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
			float lateral = dot(tangent, right) + ripple * 0.042;
			float along = dot(tangent, cross(n, right));
			float reach = (street.x - sign(lateral) * x) / max(abs(lateral), 0.055);
			float s = UV.y + reach * along + ripple * 1.55;
			if (guide_lap > 0.0) {
				s = mod(s, guide_lap);
			}
			vec4 shop = textureLod(shop_lights, vec2(s * street.y, lateral < 0.0 ? 0.25 : 0.75), 0.0);
			float height = reach * slope + ripple * 2.1;
			float show = shop.a * (1.0 - smoothstep(26.0, 58.0, reach)) * (1.0 - smoothstep(14.0, 24.0, height));
			float band = 1.0 - smoothstep(0.45, 2.9, abs(height - 4.0));
			float panes = smoothstep(0.17, 0.78, fract(s * 0.19)) * (0.58 + 0.42 * grit);
			vec3 windows = mix(vec3(0.22, 0.57, 1.0), vec3(1.0, 0.56, 0.22), shop.r);
			vec3 spill = mix(windows * (0.14 + 0.52 * panes), shop.rgb * 1.18 + 0.065, band);
			EMISSION += spill * show * film * (0.34 + 0.54 * water);
		}
		vec3 shine = vec3(0.0);
		for (int i = 0; i < lamp_count; i++) {
			vec3 delta = lamp_positions[i] - wp;
			float fade = 1.0 - smoothstep(44.0, 66.0, length(lamp_positions[i] - CAMERA_POSITION_WORLD));
			float beam = glint(delta, n, tangent, side, slope, ripple, 0.54, 2.1 + 0.8 * water);
			shine += lamp_colour * fade * (beam * 1.65 + 0.09 / (1.0 + dot(delta, delta) * 0.024));
		}
		if (horizontal < 14.0) {
			float rear = glint(tail_left - wp, n, tangent, side, slope, ripple, 0.23, 0.47)
				+ glint(tail_right - wp, n, tangent, side, slope, ripple, 0.23, 0.47);
			shine += vec3(1.0, 0.018, 0.008) * rear * (braking ? 1.85 : 0.76);
		}
		EMISSION += shine * film;
	}
	// Dry concrete under cover. The broad sheen follows the paired ceiling
	// lamps, never the rain or the exterior sky. Keep paint and guidance clear.
	if (UV2.x > 0.0) {
		float rows = 1.0 - smoothstep(0.14, 1.65, abs(abs(x) - 1.8));
		float pool = mix(tube_spill(UV2.y), 0.62, smoothstep(0.08, 0.24, end_aa));
		float stone = 0.26 + 0.67 * tex.g + 0.32 * grit;
		vec3 wash = TUBE_WARM * (0.035 + 0.24 * pool * (0.35 + 0.65 * rows));
		wash += TUBE_COOL * (0.05 + 0.21 * verge);
		EMISSION += wash * stone * UV2.x * (1.0 - 0.75 * max(edge, centre));
	}
	// World-anchored chevrons use the road's own depth, slopes and surface.
	// No extra draw pass, texture reads or scrolling geometry.
	if (guide.w > 0.0 && line_sample.y > 0.0) {
		float ahead = UV.y - guide.x;
		if (guide_lap > 0.0 && ahead < -0.5 * guide_lap) {
			ahead += guide_lap;
		}
		float lateral = abs(x - line_sample.x);
		if (ahead > 0.0 && ahead < guide.y && lateral < 1.0) {
			float phase = abs(fract((UV.y + lateral * 1.55) / 5.0 + 0.5) - 0.5) * 5.0;
			float blur = clamp(end_aa * 18.0 + aa, 0.08, 0.78);
			float mark = (1.0 - smoothstep(0.50 - blur, 0.50 + blur, phase))
				* (1.0 - smoothstep(0.65 - aa, 0.65 + aa, lateral));
			float fade = smoothstep(3.0, 9.0, ahead) * smoothstep(0.0, 17.0, guide.y - ahead);
			float intensity = 0.82 * mark * fade * guide.w * line_sample.y;
			vec3 ink = mix(vec3(0.025, 0.90, 0.68), vec3(1.0, 0.56, 0.04), smoothstep(0.0, 0.5, guide.z));
			ink = mix(ink, vec3(1.0, 0.065, 0.025), smoothstep(0.5, 1.0, guide.z));
			ALBEDO = mix(ALBEDO, ink, intensity);
			EMISSION = mix(EMISSION, ink * 0.76, intensity);
		}
	}
}
