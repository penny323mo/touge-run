vec2 rotor(float a) {
	return vec2(cos(a), sin(a));
}

vec2 turn_pair(vec2 p, vec2 cs) {
	return vec2(dot(p,vec2(cs.x,-cs.y)),dot(p,cs.yx));
}

// The route turns the root by +/-180 degrees. The two shoes take four
// short steps in alternation. On each support interval a foot keeps its
// original world yaw while the local rotation cancels the root's yaw.
// x/y = inside/outside foot angle, z/w = inside/outside foot lift.
vec4 pivot_steps(float turn) {
	float u = abs(turn);
	vec4 f = smoothstep(vec4(0.,.25,.5,.75),vec4(.25,.5,.75,1.),vec4(u));
	vec2 heading = vec2(.44,.56)*f.xy + vec2(.56,.44)*f.zw;
	vec4 arc = 4.*f*(vec4(1.)-f);
	return vec4(sign(turn)*3.14159265*(vec2(u)-heading),arc.xy+arc.zw);
}

// Heel plant, flat sole, toe-off, then a smooth recovery. Within support,
// local +Z motion exactly cancels the instance's -Z motion. The pitch axis
// lies on the sole, first at the heel and finally at the leading toe edge.
void walk_leg(inout vec3 p, inout vec3 n, float q, float side, float walk,
		float hip_y, float sway, float cycle_cos, vec2 swivel, float edge) {
	float recovery = clamp((q-.531)/.469,0.,1.);
	float travel = 1.36*(q-smoothstep(0.,1.,recovery))-.280;
	float pitch = .22*(1.-smoothstep(0.,.085,q))
		-.82*smoothstep(.348,.612,q)+1.04*smoothstep(.612,.912,q);
	// Exchange pivots only on the flat sole or in mid-air. Switching at
	// the zero crossing of a moving foot would jerk the knee in recovery.
	float pivot = q < .22 ? .068 : mix(-.174,.068,smoothstep(.72,.89,q));
	float lift = sin(3.14159265*recovery);
	float rest_z = -.024*side;
	float shift = .012*side*(1.-walk);
	float sole_z = mix(rest_z,travel,walk);
	float rise = .052*lift*lift*walk;
	if (edge != 0.) {
		// A neutral stance cannot be the same as a full heel strike.
		// Put one short collecting step next to the long stride at each
		// endpoint. Interpolate planted WORLD locations only in flight.
		bool zero_leg = fract(q-.5*edge+.25) < .5;
		bool short_step = zero_leg == (edge > 0.);
		float t = abs(edge);
		float finish = edge > 0. ? 1. : .938;
		float u = short_step ? smoothstep(0.,.225,t) : smoothstep(.225,finish,t);
		float target = edge > 0. ? (short_step ? -.28 : -.96) : (short_step ? .4 : 1.08);
		sole_z = .68*edge+mix(rest_z,target,u);
		rise = (short_step ? .042 : .050)*4.*u*(1.-u);
		shift = .012*side*(1.-u);
		pitch *= (short_step ? u : smoothstep(.225,.56,t));
	} else {
		pitch *= walk;
	}
	if (abs(swivel.x)+swivel.y > .00001) {
		// Rotate about the centre between the two soles. Fade the twist out
		// before the hip. A small outward arc keeps passing shoes separated.
		float centre_x = .078*side;
		vec2 step_xz = turn_pair(vec2(centre_x+shift+.014*side*swivel.y,rest_z),rotor(swivel.x));
		shift = step_xz.x-centre_x;
		sole_z = step_xz.y;
		vec2 twist = rotor(swivel.x*(1.-smoothstep(.09,.75,p.y)));
		p.xz = vec2(centre_x,0.)+turn_pair(p.xz-vec2(centre_x,0.),twist);
		n.xz = turn_pair(n.xz,twist);
	}
	vec2 sole = rotor(pitch);
	vec2 contact = vec2(rise+.048*swivel.y,sole_z+pivot);
	if (p.y < .090) {
		p.x += shift;
		p.yz = contact + turn_pair(p.yz-vec2(0.,pivot),sole);
		n.yz = turn_pair(n.yz,sole);
		return;
	}
	vec2 ankle = contact + turn_pair(vec2(.081,-pivot),sole);
	vec2 hip = vec2(hip_y,-.009*side*walk*cycle_cos);
	vec2 axis = hip-ankle;
	float length_sq = dot(axis,axis);
	// Two 419 mm links. Bend towards -Z on both sides. The knee ring
	// uses their bisector so both trouser panels meet on the same contour.
	float bend = sqrt(max(0.,(.419*.419)/length_sq-.25));
	vec2 knee = .5*(hip+ankle) + vec2(axis.y,-axis.x)*bend;
	vec2 link = normalize(mix(knee-ankle,hip-knee,smoothstep(.45,.55,p.y)));
	p.x += mix(shift,sway,clamp((p.y-.081)/.838,0.,1.));
	p.yz = knee + turn_pair(p.yz-vec2(.500,0.),link);
	n.yz = turn_pair(n.yz,link);
}
