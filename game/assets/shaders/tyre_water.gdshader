shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// xy = half track and plume length in metres. z = coverage. w = travel.
uniform vec4 axle = vec4(0.8, 3.4, 0.0, 0.0);
uniform sampler2D breakup : filter_linear_mipmap, repeat_enable;
uniform bool night = false;
uniform float stop_light = 0.0;
varying float lane;

void vertex() {
	lane = sign(VERTEX.x);
	float t = UV.y;
	float across = 2.0 * UV.x - 1.0;
	// Wheel-speed-dependent ballistic arc, narrow and attached at the tyre.
	// Travel wraps at 16. Keep both swells continuous across that seam.
	float swell = sin(11.5 * t + 1.7 * lane - axle.w * 2.35619449);
	float curl = sin(15.0 * t - 2.4 * across + lane + axle.w * 1.57079633);
	float width = 0.17 + t * (1.15 + 0.16 * swell);
	float drift = (0.14 + 0.52 * t + 0.12 * curl) * t;
	float crown = 1.0 - across * across;
	float lift = (0.09 + 0.95 * t - 0.72 * t * t) * (0.44 + 0.56 * axle.z);
	VERTEX = vec3(lane * (axle.x + drift + across * width),
		crown * lift * (1.0 + 0.22 * curl + 0.24 * swell) + 0.08 * t, 0.055 + t * axle.y);
}

void fragment() {
	float t = UV.y;
	float across = 2.0 * UV.x - 1.0;
	// Scroll two scales of the asphalt's existing noise map. Avoid time-based
	// UV animation so a pause holds the shape beside the stopped image.
	vec2 uv = vec2(UV.x * 0.81 + lane * 0.37, t * 1.8 - axle.w * 0.5);
	float coarse = texture(breakup, uv).r;
	float grain = texture(breakup, uv * vec2(3.7, 2.0) + vec2(t, lane)).r;
	float lace = clamp(coarse * 0.94 + grain * 1.08 - 0.36, 0.05, 1.0);
	float fall = smoothstep(0.0, 0.11, t) * (1.0 - smoothstep(0.13, 1.0, t));
	float edge = 1.0 - smoothstep(0.06, 0.95, abs(across) + 0.58 * (0.5 - coarse));
	vec3 water = night ? vec3(0.51, 0.60, 0.75) : vec3(0.72, 0.81, 0.88);
	vec3 rear = vec3(0.33, 0.02, 0.005) * (0.24 + stop_light) * (1.0 - smoothstep(0.0, 0.51, t));
	ALBEDO = water * (0.85 + 0.27 * grain) + rear;
	ALPHA = 0.48 * axle.z * fall * edge * lace;
}
