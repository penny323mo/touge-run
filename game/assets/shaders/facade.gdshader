shader_type spatial;
// City building facade for box instances: scanned wall material (CC0), window grid with frames and
// sills, sky-reflecting glass, some lit rooms, storefront + signage band at street level.
// Instance colour: r = window proportions seed, g = style (3 wall materials or glass tower), b = lighting seed.
uniform sampler2D wall_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // concrete tiles
uniform sampler2D wall_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // facade tiles
uniform sampler2D wall_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // brick
uniform float lit_ratio = 0.2;
varying vec3 wp;
varying vec3 wn;
varying float base_y;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	base_y = (MODEL_MATRIX * vec4(0.0, -0.5, 0.0, 1.0)).y;
}
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
void fragment() {
	vec3 n = normalize(wn);
	float roof = step(0.5, abs(n.y));
	float along = abs(n.x) > abs(n.z) ? wp.z : wp.x;
	float hy = wp.y - base_y;
	float style = COLOR.g;
	float glass_tower = step(0.78, style);
	// wall material
	vec2 wuv = vec2(along, wp.y) * 0.22;
	vec3 wall = style < 0.3 ? texture(wall_a, wuv).rgb : (style < 0.55 ? texture(wall_b, wuv).rgb : texture(wall_c, wuv * 1.3).rgb);
	wall *= 0.7 + 0.5 * COLOR.b;
	wall = mix(wall, vec3(0.045, 0.05, 0.058), glass_tower);          // mullions / spandrels on towers
	// street level
	float ground_h = 4.4;
	float street = 1.0 - step(ground_h, hy);
	// window grid above street level
	vec2 cell_size = mix(vec2(2.5 + COLOR.r * 1.3, 3.2), vec2(1.7, 3.5), glass_tower);
	vec2 guv = vec2(along, hy - ground_h) / cell_size;
	vec2 cell = floor(guv);
	vec2 f = fract(guv);
	vec2 lo = mix(vec2(0.17, 0.26), vec2(0.04, 0.07), glass_tower);
	vec2 hi = mix(vec2(0.83, 0.84), vec2(0.96, 0.93), glass_tower);
	float win = step(lo.x, f.x) * step(f.x, hi.x) * step(lo.y, f.y) * step(f.y, hi.y) * (1.0 - street);
	float frame = (step(lo.x - 0.03, f.x) * step(f.x, hi.x + 0.03) * step(lo.y - 0.04, f.y) * step(f.y, hi.y + 0.03)) * (1.0 - street) - win;
	float sill = step(f.y, 0.045) * (1.0 - street) * (1.0 - glass_tower);
	float h = hash(cell + COLOR.rb * 91.0);
	float lit = step(1.0 - lit_ratio, h);
	// storefront: big panes, mostly lit, signage band on top
	vec2 suv = vec2(along / 4.2, hy / ground_h);
	vec2 sf = fract(suv);
	float pane = step(0.06, sf.x) * step(sf.x, 0.94) * step(0.1, sf.y) * step(sf.y, 0.72) * street;
	float sign_band = step(0.78, sf.y) * step(sf.y, 0.97) * step(0.08, sf.x) * step(sf.x, 0.92) * street;
	float sh = hash(floor(suv) + COLOR.gb * 37.0);
	float shop_lit = step(0.3, sh);
	float sign_on = step(0.45, fract(sh * 5.7));
	vec3 sign_col = 0.5 + 0.5 * cos(6.2831 * (fract(sh * 3.3) + vec3(0.0, 0.33, 0.67)));

	float glass = max(win, pane) * (1.0 - roof);
	vec3 alb = wall;
	alb = mix(alb, wall * 0.55, clamp(frame, 0.0, 1.0));
	alb = mix(alb, wall * 0.7, sill);
	alb = mix(alb, wall * 0.8, street * (1.0 - pane));
	alb = mix(alb, vec3(0.04, 0.055, 0.075), glass);
	alb = mix(alb, vec3(0.1, 0.1, 0.105), roof);
	ALBEDO = alb;
	ROUGHNESS = mix(0.88, 0.07, glass);
	METALLIC = glass * 0.82;
	SPECULAR = 0.5;
	vec3 warm = mix(vec3(1.0, 0.78, 0.46), vec3(0.72, 0.86, 1.0), step(0.82, fract(h * 7.3)));
	// interiors: brighter near the ceiling, a darker "furniture" band low down, so lit rooms are not flat cards
	float room = mix(0.45, 1.0, smoothstep(lo.y, hi.y, f.y)) * (0.75 + 0.25 * step(0.5, fract(h * 13.0 + f.x)));
	vec3 em = win * lit * warm * room * (0.22 + 0.4 * fract(h * 3.1));
	float shop_grad = mix(0.55, 1.0, smoothstep(0.1, 0.72, sf.y)) * (0.8 + 0.2 * step(0.5, fract(sf.x * 3.0 + sh)));
	em += pane * shop_lit * vec3(1.0, 0.82, 0.58) * 0.5 * shop_grad;
	em += sign_band * sign_on * sign_col * 0.85;
	EMISSION = em * (1.0 - roof);
}
