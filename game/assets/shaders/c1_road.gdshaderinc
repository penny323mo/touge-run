// Tokyo outer loop. Positions along the road are measured in the survey's
// forward direction. The reverse event keeps the same physical paint.
uniform vec3 c1_portals_a;
uniform vec3 c1_portals_b;

float c1_lamp_origin(float s) {
	vec3 a = c1_portals_a;
	vec3 b = c1_portals_b;
	if (s>=b.x) return s>=b.z ? b.z : (s>=b.y ? b.y : b.x);
	return s>=a.z ? a.z : (s>=a.y ? a.y : a.x);
}

float c1_zone(float s, float a, float b, float run) {
	return smoothstep(a-run,a,s)*(1.-smoothstep(b,b+run,s));
}

vec3 c1_paint(float x, float s, float w, vec2 aa) {
	// Edobashi widens on the outside of the turn. The other fan is between
	// Shiodome and Hamazakibashi. Fade the extra lane out at the merge nose.
	float edo = c1_zone(s,9405.,10018.,38.);
	float bay = c1_zone(s,12106.,13218.,40.);
	float split = max(edo,bay)*smoothstep(4.45,5.15,w);
	float inner = abs(x);
	float limit = w-.48;
	float pair = (limit*.333)*split;
	float running = hk_line(inner-pair,.077,aa.x);
	float dash = hk_line(mod(s+4.,10.)-5.,2.42,max(.003,aa.y));
	// Solid lines in the climbing spiral and the tighter tunnel bends.
	float fixed_line = max(max(c1_zone(s,2700.,3190.,1.),c1_zone(s,3800.,4516.,1.)),
		max(c1_zone(s,11210.,11650.,1.),c1_zone(s,11957.,12208.,1.)));
	float yellow = fixed_line*running;
	float white = running*dash*(1.-fixed_line);
	float edge = hk_line(inner-limit,.083,aa.x);
	float curve = max(max(c1_zone(s,830.,1130.,17.),c1_zone(s,9150.,9620.,26.)),
		max(c1_zone(s,11760.,12188.,14.),c1_zone(s,12576.,12816.,16.)));
	float dots = hk_line(mod(s+1.34,3.)-1.5,.69,aa.y);
	edge = max(edge,curve*dots*hk_line(inner-limit+.217,.114,aa.x));
	// Paint a progressively wider gore on the closed ramp side. The taper
	// always stays inside the two actual bridge edges.
	float left = max(c1_zone(s,604.,714.,47.),c1_zone(s,8996.,9240.,49.));
	float right = max(c1_zone(s,10426.,10530.,31.),c1_zone(s,13316.,13428.,55.));
	float width = max(left,right)*clamp(w-3.22,.22,1.28);
	float off = limit-(right>left?x:-x);
	float slash = hk_line(mod(s-.94*off,2.9)-1.45,.234,aa.x+aa.y);
	float wedge = (1.-smoothstep(width-aa.x,width+aa.x,off))*step(0.,off);
	float gore = max(hk_line(off-width,.077,aa.x),wedge*slash);
	white = max(white, gore*smoothstep(.04,.25,width));
	return vec3(white,edge,yellow);
}

vec3 c1_surface(vec3 base, float x, float s, vec2 aa, float grit, float asphalt) {
	vec3 aggregate = vec3(.241,.253,.262)*(.79+.58*asphalt+.17*grit);
	// Recent and weathered surface courses meet at a paving joint.
	float pass = smoothstep(-.94,.78,x+.3)*(1.-smoothstep(1.5,10.,aa.y));
	float slab = c1_zone(s,7380.,8226.,.2)+c1_zone(s,12042.,13002.,.2);
	vec3 colour = mix(base,aggregate,.66)*(.954+pass*.054-slab*.063);
	// A narrow expansion joint and opposing steel teeth. Suppress their
	// high frequency response when the footprint spans more than a joint.
	float dx = hk_line(mod(s+7.,38.)-19.,.096,aa.y);
	float steel = hk_line(mod(s+7.-.042*sign(sin(x*30.)),38.)-19.,.023,aa.y);
	float deck = max(1.-smoothstep(2030.,2160.,s),max(c1_zone(s,6865.,9730.,57.),smoothstep(12416.,12495.,s)));
	colour *= 1.-.48*dx*deck;
	colour += vec3(.065,.071,.074)*steel*deck;
	float caution = max(max(c1_zone(s,9120.,9250.,4.),c1_zone(s,11240.,11315.,3.)),
		max(c1_zone(s,11816.,11942.,4.),c1_zone(s,12624.,12693.,3.)));
	float band = hk_line(mod(s,23.)-12.,1.238,aa.y);
	colour = mix(colour,vec3(.454,.165,.106)*(.7+.47*grit),.72*band*caution);
	// Oxide anti-skid surfacing on both approaches to Uneme Bridge.
	// Tyre paths polish the ceramic grain back to the grey binder.
	float uneme = c1_zone(s,11416.,11546.,max(.13,aa.y));
	float polished = 1.-smoothstep(.08,.49+aa.x,abs(abs(abs(x)-1.79)-.78));
	float coverage = uneme*(.89-.27*polished-.125*grit);
	vec3 oxide = vec3(.395,.159,.121)*(.70+.39*grit+.45*asphalt);
	return mix(colour,oxide,coverage);
}
