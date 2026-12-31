// Macau, turn 3. All distances are metres in the forward road mesh.
// Worn road paint follows the same triangles as the wheel contact patch.
// A stripe narrower than a screen pixel fades to its average coverage.
float lisboa_strip(float at, float half_span, float footprint) {
	float filter_size = max(.004, footprint);
	float area = min(1.,half_span/filter_size);
	float reach = max(filter_size,half_span);
	float fringe = min(filter_size,half_span);
	return area*(1.-smoothstep(reach-fringe,reach+fringe,abs(at)));
}


vec4 lisboa_surface(vec3 base, vec2 road, float rail, vec2 footprint, float stone, float grit, float rubber) {
	float x = road.x;
	float s = road.y;
	float inner = rail-x;
	float dx = footprint.x;
	float ds = footprint.y;
	vec3 pigment = base;
	float beads = 0.;
	float grain = clamp(.48+1.48*stone+.26*grit,.51,1.);
	float load = clamp(rubber*1.5,0.,1.);
	// The city crossing is oblique to the local track tangent. Way
	// 306158686 fixes the crossing axis. Leave both gutters unpainted.
	float stripe_s = s-1860.92+.205*x;
	float crossing = lisboa_strip(stripe_s,1.57,ds+.205*dx);
	float band = abs(fract((x-.16)/.915+.5)-.5)*.915;
	float zebra = lisboa_strip(band,.231,dx);
	zebra = mix(zebra,.505,smoothstep(.26,.7,dx));
	float pass = crossing*zebra*smoothstep(.67,1.24,rail-abs(x));
	float chalk = pass*clamp(grain-.24-.33*load,.19,.73);
	pigment = mix(pigment,vec3(.67,.662,.604)*(.61+.54*stone),chalk);
	beads = chalk*.64;
	if (inner<2.64) {
		// The inner chevrons are on the asphalt between the blocks and
		// the Armco. Their tip closes up before the two yellow lines.
		float bulge = smoothstep(1831.,1848.,s)*(1.-smoothstep(1850.,1856.7,s));
		float toe = .245+bulge*1.14;
		float fade = smoothstep(1819.,1823.,s)*(1.-smoothstep(1855.3,1856.8,s));
		float ramp = dx+ds*.19;
		float rim = lisboa_strip(inner-toe-.283,.283,ramp)*fade;
		float piece = lisboa_strip(fract((s-.29)*.5+.5)-.5,.25,.5*ds);
		piece = mix(piece,.5,smoothstep(.43,1.1,ds));
		vec3 block = mix(vec3(.61,.025,.032),vec3(.86,.841,.766),piece);
		float heel = lisboa_strip(inner-toe-.605,.053,ramp)*fade;
		float pen = lisboa_strip(inner-(toe+.22)*.5,max(.001,(toe-.22)*.5),ramp);
		float diagonal = abs(fract((s+inner*1.14)*.736+.56)-.5);
		float slash = lisboa_strip(diagonal,.078,(ds+1.14*dx)*.736);
		slash = mix(slash,.156,smoothstep(.28,.69,ds+dx));
		float box = pen*slash*smoothstep(.04,.23,bulge);
		float lead = smoothstep(1855.3,1857.,s)*(1.-smoothstep(1891.,1897.,s));
		float double_line = lisboa_strip(abs(inner-.491)-.126,.067,dx)*lead;
		float yellow = max(max(box,heel),double_line);
		float wear = min(1.,grain+.106)*(1.-.21*load);
		pigment = mix(pigment,block,rim*wear);
		pigment = mix(pigment,vec3(.91,.545,.032),yellow*wear);
		beads = max(beads,max(.62*yellow,rim*(.11+.54*piece))*wear);
	}
	// Two pairs of old lock-ups. The earlier turn-in crosses the
	// normal line, then runs wide past the worn crossing. The second
	// pair dives in late. Their spacing is a road car's track width.
	float bend = smoothstep(1824.,1850.,s);
	float exit_arc = smoothstep(1850.,1881.,s);
	float line_a = -3.41+5.31*bend-4.76*exit_arc;
	float line_b = -.91+3.52*smoothstep(1838.,1854.,s)-5.86*smoothstep(1854.,1875.,s);
	float blur = dx+.25*ds;
	float scuff = lisboa_strip(abs(x-line_a)-.789,.116,blur);
	float second = lisboa_strip(abs(x-line_b)-.838,.096,blur);
	float weight = smoothstep(1806.,1823.,s)*(1.-smoothstep(1865.,1887.,s));
	float transfer = smoothstep(1827.,1841.,s)*(1.-smoothstep(1863.,1873.,s));
	float trace = min(.71,.53*scuff*weight+.65*second*transfer)*(.51+.45*grit);
	return vec4(pigment*(1.-trace),beads*(1.-trace));
}
