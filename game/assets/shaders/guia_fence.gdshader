shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;
#include "guia_light.gdshaderinc"

uniform bool night;
uniform vec3 to_sun;
varying vec3 steel;
varying vec3 gleam;

void vertex() {
	// All positions are in survey metres. Sample shade at the actual
	// height of each tension wire on the climb and the return road.
	float cover, height;
	vec3 lamps;
	vec3 tint = city_irradiance(VERTEX,NORMAL,cover,height,lamps);
	float key = (.29 + .71 * abs(dot(NORMAL,to_sun))) * (1.0-cover);
	steel = tint * (night ? vec3(.075,.089,.128) : vec3(.24,.27,.32));
	steel += lamps * .17;
	gleam = (night ? vec3(.055,.071,.094) : vec3(.16,.18,.19) + vec3(.62,.54,.43)*key);
}

// Integrate repeated wire widths over the pixel footprint. Each of the two
// diagonals converges to its own mean before the diamonds are subpixel.
float strand(float cycles) {
	float span = max(.001,fwidth(cycles));
	const float gauge = .026;
	vec2 edge = fract(cycles) + vec2(-.5,.5) * span + gauge * .5;
	vec2 integral = floor(edge) * gauge + min(fract(edge),vec2(gauge));
	return mix((integral.y-integral.x)/span,gauge,smoothstep(.55,1.15,span));
}

void fragment() {
	float distance_m = length(VERTEX);
	vec2 q = UV*vec2(9.6,8.1);
	float a = strand(q.x+q.y);
	float b = strand(q.x-q.y);
	float span = max(fwidth(UV.y),.001);
	float cable = min(abs(UV.y-.89),min(abs(UV.y-2.92),abs(UV.y-3.256)));
	float rope = (1.-smoothstep(.007,.007+span,cable))*min(1.,.014/span);
	float bind = 1.-smoothstep(.006,.006+span,abs(UV.y-2.13));
	float diagonal = a + b - a*b;
	float detail = 1.-smoothstep(45.,147.,distance_m);
	float edge = max(rope,.49*bind*min(1.,.008/span));
	ALBEDO = steel + gleam * (.29 + .32*a + .24*edge);
	ALPHA = max(.89*diagonal,.94*edge) * detail;
}
