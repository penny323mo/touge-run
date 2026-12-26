shader_type spatial;
render_mode unshaded, cull_disabled;
// Alpha-scissor leaf cards with wrapped (half-Lambert) sun shading so back faces never go black.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D dapple : filter_linear_mipmap, repeat_enable;
uniform bool wet = false;
uniform bool night = false;
uniform float shutter_m = 0.0;
uniform float cloud_shadow = 0.0;
varying float coverage;
varying float variety;
varying vec2 world_xz;
uniform vec3 sun_dir = vec3(0.37, 0.77, 0.53);   // world space, towards the sun
uniform bool golden_hour = false;
uniform vec3 tone = vec3(1.0, 1.0, 1.0);
uniform float frost = 0.0;               // 0..1 snow dusting
uniform float blossom = 0.0;             // 1 = cherry in bloom: the leaves turn to pale pink blossom, the wood stays
uniform float wrap_min = 0.42;
uniform float wrap_gain = 0.78;
uniform vec3 shade_tint = vec3(1.0);
varying vec3 leaf_light;
uniform float sway = 0.014;              // wind: sideways lean of the card top as a fraction of its height
void vertex() {
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float sun_face = dot(wn, normalize(sun_dir)) * 0.5 + 0.5;
	float shelter = (1.0 - smoothstep(0.12, 0.84, sun_face)) * mix(0.65, 1.0, UV.y);
	leaf_light = mix(vec3(1.0), shade_tint, shelter) * (wrap_min + wrap_gain * sun_face);
	// Wind sway: the base stays planted, the crown leans. Phase comes from the instance position so
	// neighbouring trees do not move in step.
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = origin.x * 0.37 + origin.z * 0.23;
	float lift = 1.0 - UV.y;
	variety = fract(phase * 4.37);
	// Each baked tree has two perpendicular views. Ease away the edge-on
	// view before its mip chain collapses into a solid vertical stripe.
	vec3 axis = abs(VERTEX.x) > abs(VERTEX.z) ? MODEL_MATRIX[2].xyz : MODEL_MATRIX[0].xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - origin;
	float facing = abs(dot(normalize(axis.xz), normalize(to_eye.xz)));
	coverage = smoothstep(0.18, 0.55, facing);
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	if (golden_hour) {
		// Backlit crown edges transmit warm light. The shaded trunk remains cool.
		vec3 toward_tree = normalize((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD);
		float rim = smoothstep(0.68, 1.0, dot(toward_tree, sun_dir)) * smoothstep(0.27, 0.96, lift);
		leaf_light = leaf_light * vec3(0.77, 0.76, 0.86) + vec3(0.8, 0.39, 0.11) * rim;
	}
	float gust = sin(TIME * 1.1 + phase) + 0.45 * sin(TIME * 2.7 + phase * 1.7);
	VERTEX.x += gust * sway * VERTEX.y * lift;
	VERTEX.z += cos(TIME * 0.9 + phase) * sway * 0.6 * VERTEX.y * lift;
}
void fragment() {
	// Over the exposure, the displacement grows radially from the
	// vanishing point. Bound gradients at nearly edge-on crossings.
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec2 radial = SCREEN_UV - vec2(0.5, 0.57);
	float exposure = shutter_m * smoothstep(0.10, 0.44, length(radial)) / max(5.0, -VERTEX.z);
	vec2 span = (dx * radial.x * VIEWPORT_SIZE.x + dy * radial.y * VIEWPORT_SIZE.y) * exposure;
	vec4 t = textureGrad(tex, UV, dx, dy);
	// A wide isotropic footprint turned the entire crown into a flat blob.
	// Keep the central alpha cutout and integrate along the travel direction.
	vec2 shift = clamp(span * 0.24, vec2(-0.009), vec2(0.009));
	float sweep = smoothstep(0.00025, 0.002, length(shift));
	if (sweep > 0.0) {
		vec4 ahead = textureGrad(tex, UV + shift, dx * 1.27, dy * 1.27);
		vec4 behind = textureGrad(tex, UV - shift, dx * 1.27, dy * 1.27);
		vec4 ends = (ahead + behind) * 0.5;
		t = mix(t, ends, vec4(0.60, 0.60, 0.60, 0.41) * sweep);
	}
	float depth = mix(0.53, 1.0, smoothstep(0.0, 0.86, 1.0 - UV.y));          // darker towards the bottom of each card
	vec3 c = t.rgb * COLOR.rgb * tone;
	// blossom: wherever the scan is leaf-green, paint pink instead (lighter on the sunlit clusters)
	float leaf = smoothstep(-0.02, 0.06, t.g - t.r) * blossom;
	float tl = dot(t.rgb, vec3(0.3, 0.55, 0.15));
	vec3 pink = mix(vec3(0.86, 0.42, 0.56), vec3(1.0, 0.86, 0.9), smoothstep(0.08, 0.5, tl)) * (0.55 + tl * 1.5);
	c = mix(c, pink * mix(vec3(1.0), COLOR.rgb, 0.45) * tone, leaf);     // tone: the light of the hour (dark at night)
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	if (frost > 0.0) {
		// Bare low growth, blue shade and snow caught in the upper sprays.
		// Base the mask on the scan, not the brightness of the time preset.
		float ice = smoothstep(0.10, 0.63, tl + 0.48 * (1.0 - UV.y));
		vec3 wood = vec3(0.19, 0.217, 0.238) * (0.5 + 2.45 * tl);
		vec3 cap = vec3(0.924, 0.946, 0.986) * (0.757 + 0.62 * tl);
		c = mix(wood, cap, ice) * mix(0.30, 1.0, min(1.0, (lum + 0.05) / (tl + 0.055)));
		if (night) c *= vec3(0.39, 0.53, 0.697);
	}
	// Broad cool shadows and warmer outer leaves give a cluster depth
	// without adding a second layer of alpha-tested geometry.
	float canopy = textureLod(dapple, UV * vec2(0.93, 0.58) + variety, 3.0).r;
	float sunlit = smoothstep(0.24, 0.77, canopy + 0.28 * (0.52 - UV.y));
	float green = (1.0 - blossom) * (1.0 - step(0.01, frost));
	c *= mix(vec3(0.68, 0.76, 0.83), vec3(1.05, 1.06, 1.0), sunlit);
	c *= mix(vec3(1.0), mix(vec3(0.8, 0.97, 1.04), vec3(1.06, 1.0, 0.84), variety), green);
	if (cloud_shadow > 0.0) {
		float cloud = texture(dapple, world_xz * 0.0038 + TIME * vec2(0.002, -0.001)).r;
		c *= 1.0 - vec3(1.0, 0.91, 0.74) * smoothstep(0.34, 0.68, cloud) * cloud_shadow;
	}
	if (wet) {
		c *= vec3(0.76, 0.88, 0.94);
	}
	// Desaturate shadowed foliage without bleaching the spring blossom.
	float grey = dot(c, vec3(0.27, 0.63, 0.1));
	ALBEDO = mix(c, vec3(grey), 0.12 * (1.0 - blossom)) * leaf_light * depth;
	if (night) {
		// Cool skylight separates successive tree crowns from their trunks.
		ALBEDO += vec3(0.019, 0.041, 0.081) * (0.35 + 0.65 * sunlit) * leaf;
	}
	ALPHA = t.a * coverage;
	ALPHA_SCISSOR_THRESHOLD = 0.34;
}
