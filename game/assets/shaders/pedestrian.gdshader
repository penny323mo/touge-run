shader_type spatial;
render_mode cull_disabled;
#include "guia_light.gdshaderinc"

// r = forward travel / 1.36 m, modulo one. g = walk amount (0 stands).
// b = stable outfit/build seed. a = optional gait[4]. While walking it
// marks the first (+) or last (-) 0.68 m. At rest it carries signed
// turn angle divided by PI. Otherwise use zero. The route owns the clock.
uniform float sky_energy = .94;
uniform bool night = false;
uniform bool rain_gear = false;
uniform bool harbour_lamps = false;
varying vec3 wp;
// Rest-space XY. Positive mask for pack straps, negative for the brow.
varying vec3 detail_uv;

#include "pedestrian_gait.gdshaderinc"

void swing_arm(inout vec3 p, inout vec3 n, float side, float walk,
		float gait, float build_seed) {
	// Counter-swing. The sleeve and elbow move with the shoulder, the
	// hand folds an extra few degrees on the forward part of the swing.
	float swing = side*cos(gait-.10);
	if (p.y < 1.039) {
		vec2 elbow = vec2(1.039,.019);
		vec2 elbow_roll = rotor((.050-.118*swing)*walk);
		p.yz = elbow + turn_pair(p.yz-elbow,elbow_roll);
		n.yz = turn_pair(n.yz,elbow_roll);
	}
	vec2 shoulder = vec2(1.335,-.005);
	float rest = side*(.035+.046*build_seed);
	vec2 shoulder_roll = rotor(mix(rest,-.050-(.314-.037*build_seed)*swing,walk));
	p.yz = shoulder + turn_pair(p.yz-shoulder,shoulder_roll);
	n.yz = turn_pair(n.yz,shoulder_roll);
}

vec3 fabric(float seed) {
	// Sun-bleached cotton, denim, rust, jade, ochre and muted summer colours.
	if (seed < .125) return vec3(.87,.82,.70);
	if (seed < .250) return vec3(.24,.45,.65);
	if (seed < .375) return vec3(.73,.29,.18);
	if (seed < .500) return vec3(.22,.49,.43);
	if (seed < .625) return vec3(.88,.62,.23);
	if (seed < .750) return vec3(.50,.26,.34);
	if (seed < .875) return vec3(.56,.72,.77);
	return vec3(.32,.37,.47);
}

vec3 rain_fabric(float seed) {
	// Muted ochre, jade, coral, cream and steel blue under sodium lamps.
	if (seed < .16) return vec3(.92,.62,.172);
	if (seed < .38) return vec3(.65,.84,.87);
	if (seed < .50) return vec3(.85,.275,.143);
	if (seed < .64) return vec3(.316,.696,.585);
	if (seed < .78) return vec3(.962,.706,.232);
	if (seed < .90) return vec3(.92,.843,.663);
	return vec3(.285,.737,.968);
}

vec3 pigment(float material_slot, float seed, float person) {
	if (rain_gear) {
		if (material_slot > 9.5) return rain_fabric(seed);
		if (material_slot > 8.5) return vec3(.16,.18,.20);
		// Two-piece rain suits. A continuous colour down to the cuffs
		// separates the silhouette from the horizontal pool of sodium light.
		bool blue = seed >= .64 && seed < .78;
		bool red = seed >= .90;
		if (material_slot > 6.5 || material_slot < 1.5) {
			if (blue) return vec3(.46,.948,.999);
			if (red) return vec3(.998,.362,.445);
			// The second group wears ochre and mint waterproofs.
			if (seed >= .78) return vec3(.948,.712,.239);
			if (seed >= .38 && seed < .50) return vec3(.456,.937,.702);
			if (material_slot < .5) return mix(vec3(.20,.223,.254),vec3(.36,.404,.428),person);
			return mix(fabric(seed),vec3(.90,.84,.70),.32);
		}
		if ((blue || red) && abs(material_slot-4.) < .5) return vec3(.792,.824,.818);
	}
	float slot = material_slot;
	float variety = fract(seed*5.73+person*.71);
	if (slot > 6.5) {
		float sleeve = fract(2.51*seed+.27);
		if (sleeve > (slot < 7.5 ? .45 : .76)) return fabric(seed);
		slot = 2.;
	}
	if (slot < .5) {
		if (variety > .69) return vec3(.52,.435,.336);
		return mix(vec3(.115,.135,.175),vec3(.208,.283,.365),variety*1.4);
	}
	if (slot < 1.5) return fabric(seed);
	if (slot < 2.5) return mix(vec3(.49,.288,.19),vec3(.933,.706,.526),fract(person*3.29+.27));
	if (slot < 3.5) return mix(vec3(.099,.083,.081),vec3(.25,.18,.126),variety);
	if (slot < 4.5) return mix(vec3(.112,.116,.133),vec3(.72,.70,.61),step(.78,variety));
	if (slot < 5.5) return mix(vec3(.35,.317,.28),vec3(.78,.76,.70),step(.28,variety));
	return mix(vec3(.135,.165,.20),vec3(.365,.232,.151),step(.47,seed));
}

void vertex() {
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	float phase = fract(INSTANCE_CUSTOM.r);
	float walk = clamp(INSTANCE_CUSTOM.g,0.,1.);
	float seed = INSTANCE_CUSTOM.b;
	float person = fract(.183+3.718*seed);
	float contact_hint = clamp(INSTANCE_CUSTOM.a,-1.,1.);
	float turn = walk == 0. ? contact_hint : 0.;
	float edge = walk > 0. ? contact_hint : 0.;
	float drive = max(min(1.,1.04*walk),smoothstep(0.,.225,abs(edge)));
	float lead = 4.*turn*(1.-abs(turn));
	vec4 feet = vec4(0.);
	if (abs(turn) > .00001) feet = pivot_steps(turn);
	float gait = 6.28318531*phase;
	float cycle_cos = cos(gait);
	float hip_y = mix(.917,.919-.023-.015*cos(2.*gait+.30)+.003*cos(4.*gait+.42),drive);
	float sway = mix(.010*(person-.5),.020*sin(gait+.10),walk);
	hip_y -= .009*abs(lead);
	sway += .019*sign(turn)*(feet.z-feet.w);
	float side = sign(UV.y);
	float part = abs(UV.y);
	bool bag = !rain_gear && person >= .64;
	detail_uv = vec3(p.xy,0.);
	if (part > 1.5 && part < 2.5) {
		float q = fract(phase+(side < 0. ? .5 : 0.));
		vec2 swivel = side*turn < 0. ? feet.xz : feet.yw;
		walk_leg(p,n,q,side,drive,hip_y,sway,cycle_cos,swivel,edge);
	} else {
		bool arm = part > .5 && part < 1.5;
		if (arm) {
			swing_arm(p,n,side,walk,gait,person);
		} else if (part > 2.5 && part < 3.5 && !bag) {
			// Stow the pack inside the closed torso. No alpha or second draw.
			p.xz *= vec2(.55,.18);
		} else if (part < .5) {
			// Change the whole profile, including both sides of each colour seam.
			float crown = smoothstep(.34,.87,person)*smoothstep(1.528,1.685,p.y);
			p.x *= 1.+.055*crown;
			p.z += .010*crown;
			p.y += .018*crown;
			if (bag && UV.x > .5 && UV.x < 1.5) detail_uv.z = smoothstep(.00,.06,-p.z);
			if (UV.x > 1.5 && UV.x < 2.5) detail_uv.z = -smoothstep(.06,.115,-p.z);
		}
		// The raised hand, shaft and dome follow one rigid chest frame.
		bool carry = part > 3.5;
		float chest = arm || carry ? 1. : smoothstep(.919,1.32,p.y);
		float head = arm || carry ? 0. : smoothstep(1.417,1.505,p.y);
		float yaw = mix(-.107,.084,chest)*walk*cycle_cos;
		yaw = mix(yaw,.32*(person-.5)-.022*walk*cycle_cos,head);
		yaw -= lead*mix(.13*chest,.37,head);
		vec2 twist = rotor(yaw);
		p.x *= 1.+(.104*person-.052)*chest*(1.-.68*head);
		p.z -= .023*walk*chest;
		p.xz = turn_pair(p.xz,twist);
		n.xz = turn_pair(n.xz,twist);
		p.x += sway*(1.-.28*chest);
		p.y += hip_y-.919 + .036*(person-.5)*chest;
	}
	if (UV.x>9.5) detail_uv.z = 2.;
	VERTEX = p;
	NORMAL = normalize(n);
	wp = (MODEL_MATRIX*vec4(p,1.)).xyz;
	COLOR.rgb *= pigment(UV.x,seed,person);
}

void fragment() {
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	// A small figure cannot shadow the street atlas. Sample at its location
	// instead of applying the 2.05 m facade offset from the shared helper.
	float cover = 0., height = 0.;
	vec3 lamps = vec3(0.);
	vec3 energy = vec3(1.);
	if (city_uv.z > 0.) energy = city_irradiance(wp,vec3(0.,1.,0.),cover,height,lamps);
	if (harbour_lamps && night && city_uv.z > 0.) {
		lamps += textureLod(city_lamps,city_coord(wp.xz),0.).gba;
	}
	float strap = abs(abs(detail_uv.x)-(.127-.036*(detail_uv.y-1.14)));
	float aa = min(.038,max(.003,.5*fwidth(strap)));
	float ends = smoothstep(1.01,1.085,detail_uv.y)*(1.-smoothstep(1.36,1.395,detail_uv.y));
	float webbing = (1.-smoothstep(.018-aa,.018+aa,strap))*ends*max(detail_uv.z,0.);
	bool canopy = detail_uv.z>1.5;
	vec3 base = canopy ? COLOR.rgb : mix(COLOR.rgb,vec3(.124,.133,.15),.88*webbing);
	if (rain_gear) {
		// Sewn shoulder panel. Integrate the horizontal trim at distance
		// so the stripe fades into the coat instead of flickering.
		float half_pixel = max(.002,.5*fwidth(detail_uv.y));
		float seam = clamp((.059+half_pixel-abs(detail_uv.y-1.234))/(2.*half_pixel),0.,1.);
		seam = min(seam,.059/half_pixel)*(1.-step(8.5,UV.x));
		// The back of the coat returns a broad stripe of pavement light.
		// The narrower belt breaks up the fabric as the driver draws level.
		float belt = clamp((.042+half_pixel-abs(detail_uv.y-.85))/(2.*half_pixel),0.,1.);
		belt = min(belt,.042/half_pixel)*(1.-step(.5,abs(UV.y)))*step(.5,UV.x);
		// Sewn strip on each lower leg. Preserve coverage as the
		// stripe narrows below one pixel, including at oblique angles.
		float cuff = clamp((.070+half_pixel-abs(detail_uv.y-.29))/(2.*half_pixel),0.,1.);
		cuff = min(cuff,.070/half_pixel)*step(1.5,abs(UV.y))*(1.-step(.5,UV.x));
		base = mix(base,vec3(.962,.963,.852),.72*seam+.54*belt+.84*cuff);
	}
	// A subdued eye-socket shadow. Fade it before it can become a pair
	// of single-pixel dots at the distant end of the pavement.
	float face_pixel = fwidth(detail_uv.y);
	vec2 brow = vec2(abs(detail_uv.x)-.032,detail_uv.y-1.593)/vec2(.026,.012);
	float socket = (1.-smoothstep(.12,1.3,dot(brow,brow)))*(1.-smoothstep(.018,.054,face_pixel));
	base *= 1.+.34*min(detail_uv.z,0.)*socket;
	float wrap = .76+.24*n.y;
	ALBEDO = base*energy*wrap;
	EMISSION = base*lamps*(.75+.27*max(n.y,0.));
	if (night) {
		// Diffuse street light on the upper body. Keep the feet in shade
		// and use the same shop frontage field as the paving below them.
		float edge = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
		float high = smoothstep(.21,1.28,detail_uv.y);
		vec3 sky = vec3(.064,.101,.165)*(.55+.45*n.y);
		vec3 fill = sky+.22*lamps;
		// A wet canopy sees more of the sky than the legs. Broader lamp
		// bounce on the crown keeps its edge distinct from the tree line.
		if (rain_gear) {
			float up = max(0.,n.y);
			float street = clamp(dot(lamps,vec3(.32,.57,.11)),0.,1.);
			// Light below the brim comes from the paved side of the
			// promenade. Keep darker folds and a cool shoulder toward the sky.
			vec3 bounce = mix(vec3(.344,.366,.413),vec3(.545,.435,.289),street);
			vec3 sidewalk = bounce*(.69+.31*up+.87*street);
			// Rain fabric also receives light bounced up from the wet
			// stone. Keep occlusion at the grounded sole and under the hem.
			float lower = (1.-smoothstep(.49,.74,detail_uv.y))*step(1.5,abs(UV.y));
			high += lower*(.38+.20*street);
			fill += sidewalk*(canopy ? 1.72 : 1.68)*smoothstep(.025,.164,detail_uv.y);
		}
		EMISSION += base*fill*(.54+.46*high)+fill*(.13*edge*edge*high);
	} else {
		EMISSION += base*vec3(.114,.132,.159)*(.62+.44*cover)*sky_energy*wrap;
	}
	ROUGHNESS = canopy ? .48 : .86;
	SPECULAR = .16;
}
