shader_type spatial;
render_mode blend_mix, unshaded, shadows_disabled, cull_disabled, depth_draw_never;
#include "guia_light.gdshaderinc"

uniform vec3 to_sun;
uniform float cast_strength;
uniform bool lamps_on;
uniform bool wet;
varying vec2 shade;
varying float strength;

void vertex() {
	// The two local survey axes used for UV in the receiver bake.
	vec2 right = vec2(-.73491,-.67817);
	vec2 back = vec2(.67817,-.73491);
	shade = -vec2(dot(right,to_sun.xz),dot(back,to_sun.xz))/max(.12,to_sun.y);
	strength = cast_strength * smoothstep(.08,.42,to_sun.y);
	if (city_uv.z > 0. && strength > 0.) {
		vec4 horizon = textureLod(city_horizon,city_coord(VERTEX.xz),0.);
		float boundary = dot(horizon.gba,sun_channel)*255.;
		strength *= 1.-smoothstep(.35,3.2,boundary-VERTEX.y);
	}
}

// Support planes of a rectangle swept along the projected light vector.
// Treat the short front canopy and the lower open deck independently.
float swept(vec2 point, vec2 centre, vec2 extent, float top) {
	vec2 half_cast = shade*.5*top;
	vec2 p = point-centre-half_cast;
	vec2 sides = abs(p)-extent-abs(half_cast);
	vec2 axis = vec2(-shade.y,shade.x)/max(.001,length(shade));
	return max(max(sides.x,sides.y),abs(dot(axis,p))-dot(abs(axis),extent));
}

void fragment() {
	vec2 q = abs(UV)-vec2(1.08,5.64);
	float cabin = .45*(1.-smoothstep(-.15,.51,max(q.x,q.y)));
	float wheel = min(min(abs(UV.y+3.6),abs(UV.y-2.)),abs(UV.y-3.5));
	float contact = 1.-smoothstep(.105,.341,length(vec2(abs(UV.x)-1.06,wheel)));
	float lower = swept(UV,vec2(0.),vec2(1.251,5.88),3.27);
	float upper = swept(UV,vec2(0.,-3.782),vec2(1.242,1.881),4.36);
	float soft = min(.39,.102+.72*fwidth(lower));
	float cast = strength * (1.-smoothstep(-soft,soft,min(upper,lower)));
	// End on the ground mesh before the footway or the approach runs out.
	float edge = min(min(UV.x+4.75,8.-UV.x),13.-abs(UV.y));
	float occlusion = max(cast,cabin+.34*contact);
	vec3 colour = vec3(.018,.026,.041);
	if (lamps_on) {
		// Clip the two beam footprints to the same surveyed tarmac as
		// the tyres. A soft pool at the rear belongs to the two tail lamps.
		float head = max(0.,-UV.y-5.87);
		float span = abs(abs(UV.x)-.91);
		float spread = .21+.17*head;
		float white = (1.-smoothstep(.11*spread,spread,span))
				*smoothstep(.02,1.68,head)*(1.-smoothstep(2.25,6.58,head));
		vec2 tail = vec2((abs(UV.x)-1.04)*2.74,(UV.y-6.21)*.69);
		float red = (1.-smoothstep(.03,1.,dot(tail,tail)))*smoothstep(5.7,6.28,UV.y);
		float strength_m = max(white*.48,red*.62)*(wet ? .7 : .29);
		colour = mix(colour,white > red ? vec3(.47,.421,.32) : vec3(.52,.022,.006),
				strength_m/max(.001,occlusion+strength_m));
		occlusion = max(occlusion,strength_m);
	}
	ALBEDO = colour;
	ALPHA = occlusion*smoothstep(.02,1.11,edge);
}
