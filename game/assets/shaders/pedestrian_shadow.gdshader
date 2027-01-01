shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "guia_light.gdshaderinc"
#include "pedestrian_gait.gdshaderinc"

uniform vec3 to_sun;
uniform float cast_strength = 0.;
varying vec2 ground;
varying vec3 right_sole;
varying vec3 left_sole;
varying vec2 shade_axis;
varying float sun;

// The second surface of the same instance. Both feet use the same
// step function as the figure, including the short steps and turns.
vec3 foot(vec4 gait, float side) {
	float turn = gait.g == 0. ? gait.a : 0.;
	float edge = gait.g > 0. ? gait.a : 0.;
	float drive = max(min(1.,1.04*gait.g),smoothstep(0.,.225,abs(edge)));
	vec4 feet = pivot_steps(turn);
	vec2 swivel = side*turn < 0. ? feet.xz : feet.yw;
	float q = fract(gait.r+(side<0. ? .5 : 0.));
	vec3 p = vec3(.078*side,0.,-.053);
	vec3 n = vec3(0.,1.,0.);
	walk_leg(p,n,q,side,drive,.91,0.,0.,swivel,edge);
	return p;
}

void vertex() {
	ground = VERTEX.xz;
	right_sole = foot(INSTANCE_CUSTOM,1.);
	left_sole = foot(INSTANCE_CUSTOM,-1.);
	vec3 light = to_sun*mat3(MODEL_MATRIX);
	shade_axis = -light.xz * (.93/max(.89,length(light.xz)));
	sun = cast_strength*smoothstep(.06,.36,light.y);
	if (sun > 0. && city_uv.z > 0.) {
		vec3 origin = MODEL_MATRIX[3].xyz;
		vec4 horizon = textureLod(city_horizon,city_coord(origin.xz),0.);
		float boundary = dot(horizon.gba,sun_channel)*255.;
		sun *= 1.-smoothstep(.35,3.2,boundary-origin.y);
	}
}

float contact(vec3 sole) {
	vec2 delta = (ground-sole.xz)/vec2(.144,.22);
	return (1.-smoothstep(.0,1.,dot(delta,delta)))*(1.-smoothstep(.015,.132,sole.y));
}

float limb(vec2 a, vec2 b, float width) {
	vec2 v = b-a;
	float t = clamp(dot(ground-a,v)/max(.0001,dot(v,v)),0.,1.);
	return 1.-smoothstep(.44*width,width,length(ground-a-t*v));
}

void fragment() {
	float local = max(contact(right_sole),contact(left_sole));
	float ambient = .17*(1.-smoothstep(.04,.56,length(ground*vec2(1.36,1.))));
	vec2 hip = shade_axis*.49;
	float legs = max(limb(right_sole.xz,hip,.118),limb(left_sole.xz,hip,.118));
	float torso = limb(hip,shade_axis*.84,.222);
	float falloff = 1.-smoothstep(.73,.955,length(ground));
	float cast = max(legs,torso)*sun*falloff;
	ALBEDO = vec3(.018,.022,.033);
	ALPHA = max(ambient+.40*local,cast);
}
