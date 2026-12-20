shader_type spatial;
// City building facade for box instances: scanned wall material (CC0), window grid with frames and
// sills, sky-reflecting glass, some lit rooms, storefront + signage band at street level.
// Instance colour: r = window proportions seed, g = style (3 wall materials or glass tower), b = lighting seed.
uniform sampler2D wall_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // concrete tiles
uniform sampler2D wall_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // facade tiles
uniform sampler2D wall_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // brick
// Photographed curtain-wall facades (ambientCG, CC0) for the towers: real mullions, spandrels and
// lit offices instead of the drawn grid. One tile = 8 storeys.
uniform sampler2D tower_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tower_a_em : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tower_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tower_b_em : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tower_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float photo = 0.0;          // 1 when the tower textures are set
uniform float lit_ratio = 0.36;
uniform float twilight = 0.0;
uniform vec3 to_sun;
uniform bool night = false;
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
	// Weathering: rain streaks running down from the parapet, soot near the pavement, so a wall is
	// not one evenly lit sheet of texture.
	float streak = hash(vec2(floor(along * 2.3), COLOR.b * 17.0));
	wall *= 1.0 - 0.22 * streak * smoothstep(0.0, 14.0, hy) * step(0.55, streak);
	wall *= mix(0.62, 1.0, smoothstep(0.0, 3.2, hy));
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

	// shop front detail: entrance door, awning strip under the sign, kick plate, mullion
	float door_shop = step(0.55, fract(sh * 9.1));
	float door = step(0.38, sf.x) * step(sf.x, 0.62) * step(0.0, sf.y) * step(sf.y, 0.62) * street * door_shop;
	float door_frame = door * (1.0 - step(0.405, sf.x) * step(sf.x, 0.595) * step(sf.y, 0.585) * (1.0 - step(0.492, sf.x) * step(sf.x, 0.508)));
	float mullion = pane * (1.0 - door) * step(abs(fract(sf.x * 2.0 + 0.5) - 0.5), 0.02);
	float awning = step(0.72, sf.y) * step(sf.y, 0.78) * step(0.04, sf.x) * step(sf.x, 0.96) * street;
	// signage: a row of blocky 3x5 "characters" so the band reads as lettering, not a colour swatch
	vec2 sg = vec2((sf.x - 0.08) / 0.84, (sf.y - 0.78) / 0.19);
	float nchar = 4.0 + floor(fract(sh * 17.3) * 5.0);
	float cx = sg.x * (nchar + 1.0) - 0.5;
	float ci = floor(cx);
	vec2 gp = vec2((fract(cx) - 0.14) / 0.72, (sg.y - 0.24) / 0.52);
	float in_glyph = step(0.0, gp.x) * step(gp.x, 1.0) * step(0.0, gp.y) * step(gp.y, 1.0) * step(0.0, ci) * step(ci, nchar - 1.0);
	vec2 px = floor(vec2(gp.x * 3.0, gp.y * 5.0));
	float mx = min(px.x, 2.0 - px.x);                                   // mirrored columns: looks like letterforms
	float bit = step(0.42, hash(vec2(ci * 5.0 + mx, px.y) + sh * 53.0));
	bit = max(bit, step(px.x, 0.5) * step(0.3, hash(vec2(ci, sh * 7.0))));   // most glyphs get a full stem
	float glyph = 0.0 * in_glyph * bit;      // the blocky pseudo-lettering read as a retro game: plain light boxes now, real lettering is on the ad boards
	float sign_dark = 0.0 * sh;                       // dark board with neon letters, or lit box with dark letters
	float sign_edge = sign_band * (1.0 - step(0.03, sg.x) * step(sg.x, 0.97) * step(0.1, sg.y) * step(sg.y, 0.9));

	float glass = max(win, pane * (1.0 - door_frame)) * (1.0 - roof);
	vec3 alb = wall;
	alb = mix(alb, wall * 0.55, clamp(frame, 0.0, 1.0));
	alb = mix(alb, wall * 0.7, sill);
	alb *= 1.0 - 0.25 * (1.0 - street) * (1.0 - glass_tower) * (1.0 - smoothstep(0.0, 0.16, f.y - 0.045)) * step(0.045, f.y);   // shadow under each sill line
	alb = mix(alb, wall * 0.8, street * (1.0 - pane));
	alb = mix(alb, vec3(0.04, 0.055, 0.075), glass);
	alb = mix(alb, vec3(0.06, 0.06, 0.065), max(door_frame, mullion));
	alb = mix(alb, sign_col * 0.22 + 0.03, awning);
	alb = mix(alb, mix(sign_col * 0.5, vec3(0.03), sign_dark), sign_band);
	alb = mix(alb, vec3(0.75), sign_edge * (1.0 - sign_dark));
	alb = mix(alb, vec3(0.1, 0.1, 0.105), roof);
	// towers: the photographed facade above street level
	float tower = glass_tower * photo * (1.0 - street) * (1.0 - roof);
	vec2 tuv = vec2(along, hy - ground_h) / 27.0 + COLOR.rb * 7.0;
	float pick = fract(COLOR.r * 3.7 + COLOR.b * 1.3);
	vec3 tcol = pick < 0.4 ? texture(tower_a, tuv).rgb : (pick < 0.75 ? texture(tower_b, tuv).rgb : texture(tower_c, tuv).rgb);
	vec3 tem = pick < 0.4 ? texture(tower_a_em, tuv).rgb : (pick < 0.75 ? texture(tower_b_em, tuv).rgb : vec3(0.0));
	alb = mix(alb, tcol * (0.75 + 0.35 * COLOR.b), tower);
	ALBEDO = alb;
	glass *= 1.0 - max(mullion, awning);
	glass = mix(glass, 0.85, tower);
	ROUGHNESS = mix(0.88, 0.07, glass);
	METALLIC = glass * 0.82;
	SPECULAR = 0.5;
	vec3 warm = mix(vec3(1.0, 0.78, 0.46), vec3(0.72, 0.86, 1.0), step(0.82, fract(h * 7.3)));
	// interiors: brighter near the ceiling, a darker "furniture" band low down, so lit rooms are not flat cards
	float room = mix(0.45, 1.0, smoothstep(lo.y, hi.y, f.y)) * (0.75 + 0.25 * step(0.5, fract(h * 13.0 + f.x)));
	vec3 em = win * lit * warm * room * (0.4 + 0.75 * fract(h * 3.1));
	// blinds / curtains drawn part of the way down in some lit rooms
	em *= 1.0 - 0.7 * step(0.6, fract(h * 23.0)) * step(mix(lo.y, hi.y, 0.35 + 0.5 * fract(h * 41.0)), f.y);
	// shop interior: ceiling light strip, shelf rows with stock, darker floor
	float shelf = 0.8 + 0.2 * smoothstep(0.3, 0.4, fract(sf.y * 5.0));
	float stock = 0.92 + 0.08 * sin(sf.x * 40.0 + sh * 20.0);      // soft variation, not pixel blocks
	float ceiling = smoothstep(0.6, 0.7, sf.y) * 0.6;
	float shop_grad = mix(0.4, 1.0, smoothstep(0.1, 0.6, sf.y)) * shelf * stock + ceiling;
	vec3 shop_tone = mix(vec3(1.0, 0.82, 0.58), vec3(0.8, 0.9, 1.0), step(0.7, fract(sh * 4.3)));
	em += pane * (1.0 - max(door_frame, mullion)) * shop_lit * shop_tone * 0.5 * shop_grad;
	vec3 neon = sign_col * sign_col * 1.6 + 0.08;
	em += sign_band * sign_on * mix(sign_col * 0.55 * (1.0 - glyph), neon * glyph * 1.5, sign_dark);
	em = mix(em, tem * vec3(1.0, 0.86, 0.66) * 1.3, tower);
	// The lower floors of a street canyon receive cool bounced light.
	// Upper floors and glass facing the open sunset pick up its warm band.
	float open = smoothstep(2.5, 24.0, hy);
	float facing = max(dot(n, to_sun), 0.0);
	float sunlit = twilight * facing * (0.17 + 0.83 * open);
	if (night || twilight > 0.0) {
		vec3 shade = night ? vec3(0.59, 0.73, 1.09) : vec3(0.64, 0.77, 1.04);
		ALBEDO *= mix(shade, vec3(1.13, 0.93, 0.76), sunlit);
		vec3 bounce = night ? vec3(0.026, 0.049, 0.115) : vec3(0.055, 0.084, 0.16);
		em += bounce * (0.46 + 0.54 * open) * (1.0 - glass * 0.52);
		em += vec3(0.5, 0.195, 0.065) * sunlit * (0.26 + 0.74 * glass);
	}
	// Distant office lights should sit in the haze rather than glitter
	// at full contrast behind the next junction. Leave the road untouched.
	float far_block = smoothstep(34.0, 156.0, length(wp - CAMERA_POSITION_WORLD));
	vec3 air = mix(vec3(0.11, 0.16, 0.26), vec3(0.36, 0.17, 0.15), twilight);
	em = mix(em, air, far_block * (night ? 0.42 : 0.32));
	EMISSION = em * (1.0 - roof);
}
