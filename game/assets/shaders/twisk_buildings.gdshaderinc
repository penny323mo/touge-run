// Only the raised Twisk district receives this pose. Keep the light
// parallel to the actual car on a climb and fade the lobe above the road.
uniform vec4 beam_lens = vec4(0.);
uniform vec3 beam_up = vec3(0.,1.,0.);
uniform vec4 beam_axis = vec4(0.);
uniform float beam_reach = 0.;
uniform vec4 verge_uv = vec4(0.);

vec3 verge_spill(vec3 p, vec3 n) {
	vec4 field = textureLod(city_lamps,(p.xz-verge_uv.xy)*verge_uv.zw,0.);
	float dy = field.a*512.-p.y;
	float vertical = smoothstep(-2.,2.,dy)*(1.-smoothstep(6.,14.,dy));
	float facing = clamp(dot(n.xz,field.gb*2.-1.),0.,1.);
	return vec3(1.,.698,.384)*field.r*vertical*(.165+.71*facing);
}

vec3 facade_beam(vec3 ray, vec3 n) {
	float span = length(ray);
	if (span>=beam_reach) return vec3(0.);
	vec3 dir = ray/max(span,.01);
	float cone = smoothstep(beam_axis.w,.96,dot(dir,beam_axis.xyz));
	float dipped = 1.-smoothstep(.043,.175,dot(dir,beam_up));
	float reach = 1.-smoothstep(7.,beam_reach,span);
	float incidence = max(0.,-dot(n,dir));
	return vec3(1.,.95,.84)*(.16+.84*incidence)
			*(cone*dipped*reach*reach*beam_lens.w*.096);
}

// Tsuen Wan. Keep the reference paint independent of the measured sky
// opening and the time of day. Only the mountain branch binds this data.
int field_cell(int code) {
	return code>=22 ? code-22 : (code==6 ? 6 : 7);
}

vec2 bay_size(int cell) {
	if (cell==0) return vec2(1.47,3.424);
	if (cell==1) return vec2(2.99,3.40);
	if (cell==2) return vec2(1.75,3.40);
	if (cell==3) return vec2(2.68,2.80);
	if (cell==4) return vec2(3.07,2.88);
	if (cell==5) return vec2(2.91,2.92);
	return cell==6 ? vec2(3.7,3.95) : vec2(2.67,2.93);
}

void tower_finish(int code, vec2 uv, vec2 area, float powered,
		inout vec3 paint, out float pane, out vec3 interior) {
	int cell = field_cell(code);
	vec2 size = bay_size(cell);
	// The ground datum follows the individual tower's surveyed platform.
	vec2 bay = (uv-vec2(0.,cell==0 ? 6.4 : 0.))/size;
	vec2 pixel = area/size;
	float span = max(pixel.x,pixel.y);
	vec2 origin = vec2(float(cell%4),float(cell/4));
	vec2 grid = vec2(4.,2.);
	vec2 sample_uv = (origin+.125+.75*fract(bay*.25))/grid;
	// The 16 px periodic gutter protects up to mip level 4. Beyond
	// that, use the exact cell mean at mip 7. No neighbouring style
	// contributes to a narrow sliver or a distant row of windows.
	float scale = max(.001,span*24.);
	vec4 field = textureLod(lights_a,sample_uv,clamp(log2(scale),0.,4.));
	if (scale>7.) {
		vec4 mean = textureLod(lights_a,(origin+.5)/grid,7.);
		field = mix(field,mean,smoothstep(7.,19.,scale));
	}
	float occupied = smoothstep(-.01,.01+area.y,uv.y);
	field = mix(vec4(.67,0.,0.,0.),field,occupied);
	// Muted room-to-room differences become one stable exposure before
	// individual windows drop below the size of a pixel.
	vec2 flat_id = floor(bay);
	float room = fract(dot(flat_id,vec2(.2147,.5893))+.1127*mod(flat_id.x*flat_id.y,13.));
	float detail = 1.-smoothstep(.21,.63,span);
	float shade = mix(.94,.72+.42*room,detail);
	vec3 glass = cell==0 ? vec3(.132,.188,.234) : vec3(.104,.156,.163);
	if (cell==2) glass = vec3(.038,.069,.098);
	// The returns of the folded glass joint use a darker laminate.
	float backing = cell==0 ? smoothstep(.095,.19,paint.r) : 1.;
	if (cell==5) glass = vec3(.073,.165,.168);
	vec3 trim = cell==0 ? vec3(.226,.239,.263) : vec3(.637,.637,.595);
	pane = field.g;
	paint = paint*field.r+glass*(shade*pane)+trim*field.b;
	paint += vec3(.09,.086,.077)*field.a;
	float light = mix(.235,smoothstep(.61,.84,room),detail);
	vec3 tint = mix(vec3(1.,.66,.372),vec3(.63,.77,.82),smoothstep(.83,.98,room)*detail);
	// Bands in the wraparound curtain wall survive at angles where the
	// vertical bars are narrower than a pixel. Fade by floor height.
	if (cell==0) {
		float row = (.5+.5*cos(6.2831853*(bay.y-.08)))*(1.-smoothstep(.18,.74,pixel.y));
		// Even the spandrel covers are glass. The backing behind them is
		// opaque, but their outer surface shares the same reflection.
		pane = (.33+.67*backing)*mix(.57,.91,pane)*(1.-.068*row);
		paint *= (.38+.62*backing)*(1.-.22*row);
		light = mix(.32,smoothstep(.59,.79,room),detail);
		field.a = min(1.,1.58*field.a)*backing;
	} else if (cell==1) {
		// Recessed openings in the warmer stone wings of the civic tower.
		paint += field.r*vec3(.171,.148,.111);
		pane *= .61;
	} else if (cell==2) {
		// Stone stringcourses interrupt the central strip every four floors.
		float step_y = abs(fract((bay.y-.24)*.25)-.5)*4.;
		float strip = (1.-smoothstep(.16-.5*pixel.y,.16+.5*pixel.y,step_y))
				*min(1.,.32/pixel.y)*occupied;
		paint = mix(paint,vec3(.574,.472,.392),strip);
		field.a *= 1.-strip;
		pane *= .73*(1.-strip);
	}
	interior = powered*tint*light*field.a*.84;
}

// Each cylinder contains the nearest surveyed face in its own distance
// band. Offset the reflected direction from the actual pane back to the
// survey origin. Clamp V at texel centres, not across adjacent cylinders.
vec4 reflected_layer(vec3 delta, vec3 ray, float radius, float slot) {
	vec3 target = delta+ray*radius;
	float span = max(.01,length(target.xz));
	float u = atan(target.z,target.x)/TAU;
	float slope = target.y/span;
	float v = clamp(.5+slope/.88,.5/96.,95.5/96.);
	vec4 field = textureLod(lights_b,vec2(u,(slot+v)/3.),0.);
	return field*(1.-smoothstep(.37,.44,slope));
}

void glass_horizon(vec3 ray, vec3 p, inout float visible, inout vec3 across) {
	vec3 delta = p-vec3(-418.,56.,236.);
	vec3 bearing = ray/max(.03,length(ray.xz));
	vec4 field = reflected_layer(delta,bearing,277.,0.);
	field += (1.-field.a)*reflected_layer(delta,bearing,581.,1.);
	field += (1.-field.a)*reflected_layer(delta,bearing,1250.,2.);
	visible = 1.-field.a;
	// The coverage has already been applied once during the offline
	// resolve. Return unassociated colours to the common sky blend.
	vec3 diffuse = field.r*vec3(.082,.176,.133)+field.g*vec3(.927,.948,.911);
	vec3 air = mix(vec3(.857,.968,1.018),vec3(.715,.544,.406),twilight);
	across = (diffuse+air*field.b)/max(field.a,.003);
	across *= night ? .16 : sky_energy;
}

float edge_strip(float d, float width, float pixel) {
	return (1.-smoothstep(width-.48*pixel,width+.48*pixel,d))*min(1.,2.*width/pixel);
}

// Local 0..1 window coordinates. The balcony and reveals cast their own
// geometric silhouette. Only the shallow interior and sash use this mask.
void village_glass(vec2 uv, vec2 area, vec3 view, vec3 n, float powered,
		inout vec3 paint, out float pane, out vec3 interior) {
	vec2 edge = .5-abs(uv-.5);
	float frame = max(edge_strip(edge.x,.049,area.x),edge_strip(edge.y,.067,area.y));
	float upright = edge_strip(abs(uv.x-.46),.016,area.x);
	float crossbar = edge_strip(abs(uv.y-.755),.018,area.y);
	float aluminium = max(frame,max(upright,crossbar));
	vec2 inside = uv-.21*vec2(dot(view.xz,vec2(n.z,-n.x)),view.y)/max(.32,dot(n,view));
	float jamb = max(abs(inside.x-.5),abs(inside.y-.5));
	float footprint = max(area.x,area.y);
	float behind = 1.-smoothstep(.45-footprint,.51+footprint,jamb);
	float proximity = 1.-smoothstep(.052,.32,footprint);
	float room = fract(dot(floor(255.*paint+.5),vec3(.272,.369,.173)));
	float curtain = smoothstep(.62,.79,room)*smoothstep(.27,.49,inside.x);
	float pleat = (.85+.15*cos(82.*inside.x))*(1.-smoothstep(.012,.061,footprint));
	float light = mix(.72,behind,proximity);
	float grime = 1.-.34*smoothstep(.69,1.,uv.y)*proximity;
	pane = (1.-aluminium)*(.64+.19*light);
	vec3 room_colour = paint*(.54+.28*light)+vec3(.127,.121,.091)*curtain*pleat;
	paint = mix(room_colour,vec3(.51,.517,.498)*(.78+.19*upright),aluminium)*grime;
	vec3 tint = room>.89 ? vec3(.6,.773,.825) : vec3(1.,.658,.365);
	interior = powered*tint*smoothstep(.48,.623,room)*pane*(.26+.57*light);
}

void village_finish(int code, vec2 uv, vec2 area, float grain, float streak,
		inout vec3 paint, out float metal) {
	metal = 0.;
	if (code==28) {
		// Small ceramic tiles and vertical staining on the older render.
		float damp = smoothstep(.49,.81,streak);
		float foot = 1.-smoothstep(.01,.91,uv.y);
		float tile = joint(uv*vec2(4.,8.),area*vec2(4.,8.));
		paint *= (.614+.137*grain)*(1.-.26*tile-.085*damp-.19*foot);
		paint *= mix(vec3(1.),vec3(.78,.839,.689),damp*(.154+.846*foot));
		// Stone courses in the retained plinth follow the survey datum.
		float plinth = 1.-smoothstep(-.14,.014,uv.y);
		float mortar = joint(uv*vec2(1.63,3.24),area*vec2(1.63,3.24));
		paint *= 1.-plinth*(.39+.15*streak+.18*mortar);
	} else if (code==30) {
		float ridges = cos(uv.x*51.)*(1.-smoothstep(.019,.089,area.x));
		paint *= .71+.18*ridges+.103*grain;
		metal = .26;
	} else if (code==31) {
		// A shallow recessed drip groove below the stone coping.
		float line = edge_strip(abs(uv.y-.872),.018,area.y);
		float toe = 1.-smoothstep(.02,.18,uv.y);
		paint *= (.735+.127*grain-.103*streak)*(1.-.33*line-.16*toe);
	} else if (code==32) {
		vec2 d = abs(uv-.5);
		float border = max(smoothstep(.405,.478,d.x),smoothstep(.37,.46,d.y));
		float grill = cos(uv.y*81.)*(1.-smoothstep(.012,.084,area.y));
		float fan = 1.-smoothstep(.265,.375,length((uv-vec2(.68,.5))*vec2(1.54,1.)));
		paint *= mix(.535+.17*grill-.21*fan,.86,border);
		metal = .19;
	}
}
