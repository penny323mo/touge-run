shader_type spatial;
render_mode cull_back;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#include "road_shadow.gdshaderinc"
uniform sampler2D road_shade : filter_linear_mipmap, repeat_disable;
uniform bool lit;
uniform bool wet;

varying vec2 station;

void vertex() {
	// For the panels only, the atlas supplies all of the pigment. Decode
	// before interpolation, including across a 64-metre byte rollover.
	vec3 code = round(COLOR.rgb * 255.);
	station = vec2(dot(code.rg,vec2(64.,.25)),code.b*(16./255.)-8.);
}

void fragment() {
	int mode = int(round(COLOR.a*255.));
	vec3 pigment = COLOR.rgb;
	vec3 print_colour = texture(atlas,UV).rgb;
	if (mode==3) {
		// The bend panels are strips of printed film at the edge of
		// the road. Their ambient return follows the same shadow as the
		// barrier, while headlamp return is strongest near face-on.
		float shadow = 0.;
		if (shade_layout.x>0.) {
			shadow = textureLod(road_shade,road_shadow_uv(station.x,station.y),1.).r;
		}
		float face = max(.0,dot(VIEW,NORMAL));
		float bounce = lit ? .31+.45*face*face : .205+.285*shadow+.096*face*face;
		float wash = (1.-.40*shadow)*(wet?.93:1.);
		EMISSION = print_colour * bounce;
		pigment = print_colour * (lit ? .16 : .73) * wash;
	} else if (mode==2) {
		pigment *= print_colour;
		// Glass beads send more light back towards an approaching driver.
		float face = max(.0,dot(VIEW,NORMAL));
		float retro = .63 + .65*pow(face,6.);
		// The green film returns less than the exposed lettering. Use
		// white coverage after mip filtering so thin strokes survive
		// grazing light and the lamps don't bleach the whole backing.
		float white = smoothstep(.11,.52,min(print_colour.r,print_colour.b));
		float board = 1.-step(.8,print_colour.r-print_colour.g);
		float gain = mix(.71,1.18,white);
		EMISSION = pigment * (lit ? retro : 1.) * gain * mix(.52,1.,board);
		pigment *= lit ? .114 : .33;
	}
	ALBEDO = pigment;
	METALLIC = mode==0 ? .32 : .03;
	ROUGHNESS = mode==0 ? .57 : (wet?.61:.69);
	SPECULAR = mode==0 ? .41 : .035;
}
