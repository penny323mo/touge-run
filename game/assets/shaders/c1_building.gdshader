shader_type spatial;
render_mode cull_disabled;
#include "horizon.gdshaderinc"
#include "c1_solar.gdshaderinc"

// C1 uses one indexed surface per cell. The alpha byte carries the panel type.
// 20 punched stone, 21 ribbon, 22 loggia, 23 hotel, 24 curtain wall,
// 25 masonry, 26 glazed brick, 27 screened aluminium.
uniform sampler2D aggregate : filter_linear_mipmap, repeat_enable;
uniform sampler2D deck : source_color, filter_linear_mipmap, repeat_enable;
uniform bool wet;
uniform bool lit;
uniform bool night;
uniform float twilight;
uniform float sky_energy;
uniform vec3 to_sun;

varying vec3 wp;

void vertex() {
	wp = VERTEX;
}

// Stable office suites, not screen-space noise. Addresses are stored as
// whole bay offsets in UV, so no CPU time, clocks or instance IDs are needed.
vec3 tenancy(vec2 cell) {
	vec3 a = fract(cell.xyx * vec3(.1301, .1783, .1069));
	a += dot(a, a.yzx + 19.85);
	return fract((a.xxy + a.yzz) * a.zyx);
}

float opening(vec2 coord, vec2 half_span, vec2 aa) {
	vec2 q = smoothstep(-aa, aa, half_span - abs(coord));
	return q.x*q.y;
}

float rail(float value, float half_width, float footprint) {
	return 1.0 - smoothstep(half_width-footprint, half_width+footprint, abs(value));
}

float courses(vec2 grid, vec2 span) {
	vec2 joint = abs(fract(grid+.5)-.5);
	vec2 seam = (1.0-smoothstep(vec2(.0),vec2(.024)+span,joint))*.026/(.026+span);
	return max(seam.x,seam.y);
}

// At oblique incidence one pixel can cross many bays but only part of a
// storey. Filter columns, equipment bands and floor slabs independently.
// Each periodic term fades to zero contrast before it becomes undersampled.
vec3 office_blocks(vec2 uv, vec2 size, vec2 span, vec3 paint, int id, float power,
		out float glass, out vec3 lamps) {
	bool office = id==21 || id==24 || id==27;
	bool home = id==22 || id==23 || id==26;
	vec2 pitch = office ? vec2(5.,9.) : vec2(4.,6.);
	if (id==21) pitch = vec2(7.,5.);
	if (id==27) pitch = vec2(3.,8.);
	vec3 rate = vec3(1./pitch,1.);
	vec3 footprint = size.xyy*rate;
	vec3 width = max(vec3(.012),.57*footprint);
	vec3 radius = vec3(office?.082:.128,home?.074:.064,.5-span.y);
	vec3 joint = abs(fract(uv.xyy*rate+.5)-.5);
	vec3 lines = 1.-smoothstep(radius-width,radius+width,joint);
	lines = (lines-2.*radius)*(1.-smoothstep(vec3(.24),vec3(.60),footprint));

	// One bank of blinds per group of rooms. Its influence goes to zero
	// on every cell edge, so the tenancy hash cannot create a hard seam.
	vec2 group = uv/vec2(pitch.x,home?2.:3.);
	vec2 zone = fract(group)*2.-1.;
	vec2 kernel = 1.-zone*zone;
	float rooms = kernel.x*kernel.y*(1.-smoothstep(.18,.61,max(footprint.x,size.y*.5)));
	vec3 occupants = tenancy(floor(group));
	float blinds = rooms*(occupants.x-.5);
	float area = clamp(3.18*span.x*span.y+.072-.39*lines.x-.55*lines.z,.025,.92);
	vec3 inside = home ? vec3(.197,.204,.208) : vec3(.139,.196,.23);
	vec3 panel = mix(paint*.94,inside+blinds*.17,area);
	float screen = 1.-(office?.38:.22)*lines.y;
	glass = area*(.55-.31*blinds)*screen;
	lamps = vec3(0.);
	if (lit) {
		float occupied = smoothstep(.36,.73,occupants.y);
		float light = .143+rooms*(.38*occupied-.124);
		vec3 lamp = home ? vec3(.94,.674,.402) : vec3(.672,.756,.824);
		lamps = lamp*power*area*light*screen;
	}
	return panel*screen;
}

void fragment() {
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 eye = mat3(INV_VIEW_MATRIX)*VIEW;
	if (dot(n,eye)<0.) {
		n = -n;
		NORMAL = -NORMAL;
	}
	vec3 ray = reflect(-eye,n);
	float facing = max(.0,dot(eye,n));
	float side = 1.-facing;
	float grazing = side*side*side;
	float sunlight = max(0.,dot(n,to_sun));
	float shadow = shade_at(wp,n);
	float street = 1.-smoothstep(8.,57.,wp.y);
	float distant = smoothstep(110.,485.,-VERTEX.z);
	int id = int(round(COLOR.a*255.));
	vec2 fp = max(vec2(.0005),fwidth(UV));
	float grain = texture(aggregate,UV*.213).r;
	float power = lit ? (night ? 1. : .54) : 0.;
	float glass = 0.;
	float metal = 0.;
	float enamel = 0.;
	vec3 emit = vec3(0.);
	vec3 body = COLOR.rgb;
	// The mesh colour is exterior paint under neutral light. Darken overhangs
	// and the foot of the street canyon before adding reflected daylight.
	float recess = 1.-.092*street-.095*max(0.,-n.y);
	bool facade = id>=20 || (id>=6 && id<=8);
	if (facade) {
		if (id<20) id = id==8 ? 22 : (id==7 ? 21 : 24);
		// Storey count is fitted to each survey plan. V is always up.
		vec2 uv = UV/vec2(2.5,3.);
		vec2 size = fp/vec2(2.5,3.);
		float resolve = 1.-smoothstep(.113,.68,max(size.x,size.y));
		vec2 span = vec2(.331,.283);
		float depth = .27;
		if (id==21) {
			span = vec2(.474,.291);
			depth = .23;
		} else if (id==22) {
			span = vec2(.412,.348);
			depth = .76;
		} else if (id==23) {
			span = vec2(.211,.229);
			depth = .22;
		} else if (id==24) {
			span = vec2(.477,.414);
			depth = .068;
		} else if (id==25) {
			span = vec2(.271,.31);
			depth = .42;
		} else if (id==26) {
			span = vec2(.279,.279);
			depth = .32;
		} else if (id==27) {
			span = vec2(.404,.319);
			depth = .39;
		}
		vec3 paint = mix(body,vec3(dot(body,vec3(.313,.552,.135))),.31);
		if (resolve<1.) {
			body = office_blocks(uv,size,span,paint,id,power,glass,emit);
		}
		// Fully minified faces skip the sash, parallax and per-room shading.
		if (resolve>0.) {
			float block_glass = glass;
			vec2 aa = clamp(size*.57,vec2(.001),vec2(.25));
			float detail = 1.-smoothstep(.028,.158,max(size.x,size.y));
			vec2 q = fract(uv)-.5;
			vec3 state = tenancy(floor(uv));
			vec3 suite = tenancy(floor(uv*vec2(.333333,1.)));
			q.y -= .022;
			float aperture = opening(q,span,aa);
			// Opposite jambs become visible when approaching and leaving a block.
			// The inner reveal sits behind the cladding and disappears in the mips.
			vec2 view_xy = vec2(dot(eye.xz,vec2(-n.z,n.x)),eye.y);
			vec2 parallax = view_xy*depth/(max(.42,facing)*vec2(2.5,3.));
			vec2 inner = q-parallax*.66;
			float reveal = aperture * opening(inner,span-.021,aa);
			float lintel = smoothstep(.0,.36,span.y-inner.y);
			float middle = rail(inner.x,id==23?.008:.014,aa.x);
			float bar = rail(inner.y-.171,.014,aa.y);
			float divider = id==21 || id==24 || id==27 ? bar : max(bar,middle);
			if (id==25) divider = max(divider,rail(inner.x-.089,.011,aa.x));
			float shade = (.65+.35*lintel)*(.84+.16*suite.z);
			// Past the sash, a blind moves against the jamb and a darker partition
			// sits farther inside. Their horizontal coverage is stable per suite.
			float edge = (.89-1.69*state.z)*span.y;
			float curtain = smoothstep(edge-aa.y,edge+aa.y,inner.y);
			curtain *= smoothstep(.31,.66,suite.x);
			float room_x = inner.x-.12*parallax.x;
			float baffle = rail(room_x+.17-.28*state.y,.018,aa.x)*detail;
			float slats = cos(inner.y*98.)*(1.-smoothstep(.011,.048,size.y));
			vec3 blind = mix(vec3(.31,.306,.285),vec3(.56,.55,.495),state.x);
			blind *= .90+.1*slats;
			// Window glass has a dark backing, with a desaturated curtain partially
			// drawn in some offices. Reveal and glazing reflect different amounts.
			vec3 pane = mix(vec3(.164,.208,.231),vec3(.287,.371,.403),state.y);
			if (id==24) pane += vec3(.036,.070,.083);
			if (id==22 || id==26) pane *= vec3(.93,.815,.76);
			pane = mix(pane*(1.-.41*baffle),blind,curtain*.89);
			pane *= shade;
			float seam = 0.;
			if (id==25 || id==26 || id==23) {
				vec2 masonry = id==26 ? vec2(3.64,7.8) : vec2(.84,1.72);
				vec2 panel = UV*masonry;
				panel.x += mod(floor(panel.y),2.)*.5;
				seam = courses(panel,fp*masonry);
			} else {
				seam = courses(uv*vec2(1.,2.),size*vec2(1.,2.));
			}
			vec3 cladding = paint*(.957+.112*grain-.33*seam);
			float sill = rail(q.y+span.y+.029,.023,aa.y);
			cladding *= 1.-.26*sill*resolve;
			vec3 trim = cladding*(.45+.26*state.y);
			vec3 panel = mix(cladding,trim,aperture);
			panel = mix(panel,pane,reveal);
			panel = mix(panel,cladding*.68,reveal*divider*detail);
			glass = reveal*(1.-.53*curtain)*(1.-divider*detail)*(.72+.28*state.x);
			if (id==22) {
				// Dark soffit, return wall, half-height parapet and the thin cap.
				float slab = 1.-smoothstep(-.23-aa.y,-.23+aa.y,q.y);
				float top_rail = rail(q.y+.224,.019,aa.y);
				float lip = rail(q.y+.407,.043,aa.y);
				panel = mix(panel*.83,cladding*(.89-.25*lip),slab);
				panel = mix(panel,vec3(.25,.25,.233),top_rail*detail);
				glass *= (1.-slab)*.79;
			}
			body = mix(body,panel,resolve);
			glass = mix(block_glass,glass,resolve);
			if (lit) {
				float group = .61*suite.y+.39*state.x;
				float occupied = smoothstep(.493,.626,group);
				float residence = (id==22 || id==23 || id==26) ? 1. : .0;
				vec3 lamp = mix(vec3(.54,.665,.78),vec3(1.,.691,.384),
						smoothstep(.47,.79,state.y+residence*.23));
				float lamp_shade = (.55+.51*state.y+.19*suite.x)*(.59+.52*smoothstep(-.26,.21,inner.y));
				float patches = occupied*reveal*(1.-divider*detail)*(.94-.4*curtain)*lamp_shade*(1.-.51*baffle);
				emit = mix(emit,lamp*power*patches*(.54+.48*suite.x),resolve);
			}
		}
	} else if (id==1) {
		metal = .39;
		body *= .905+.09*grain;
	} else if (id>=2 && id<=4) {
		glass = .94;
		body *= .67;
		if (id!=2) emit = (id==3 ? vec3(.93,.581,.345) : vec3(.411,.556,.66))*power*.66;
	} else if (id==5 || id==12) {
		emit = body*power*.91;
		if (id==5) {
			// The landmark's vermilion steel carries winter amber uplighting.
			float paint = smoothstep(.145,.32,body.r-body.b);
			vec3 lit_steel = mix(body*vec3(1.11,1.03,.92),vec3(1.37,.614,.196),paint);
			emit = lit_steel*power*(.83+.17*max(0.,-n.y));
		}
		enamel = .23;
	} else if (id==9) {
		float grille = cos(UV.y*44.)*(1.-smoothstep(.021,.135,fp.y));
		body *= .747+.12*grille;
		metal = .18;
	} else if (id==10 || id==11) {
		vec2 joint = id==10 ? vec2(.70,1.26) : vec2(2.78,4.62);
		float grout = courses(UV*joint,fp*joint);
		body *= (.81+.15*grain)*(1.-.41*grout);
		enamel = id==11 ? .205 : .05;
	} else {
		body *= .858+.158*grain;
	}
	// Upper floors receive sky. At driving height the opposite frontage
	// dominates a grazing reflection. Limit sky radiance on rain-dark stone.
	float reflectivity = max(glass,max(metal*.37,enamel*.57));
	if (reflectivity>.035) {
		vec3 cloud = textureLod(deck,sky_uv(ray,to_sun),wet ? 4.1 : 3.14).rgb;
		vec3 sky = sky_radiance(cloud,ray,to_sun,twilight)*sky_energy;
		float clear = smoothstep(-.217,.28,ray.y-.055*street);
		vec3 ground = vec3(.191,.215,.224)*(night ? .33 : 1.);
		float neighbour = city_silhouette(wp+n*1.5,ray);
		vec3 opposite = mix(vec3(.176,.194,.212),vec3(.357,.337,.297),sunlight);
		opposite *= night ? .26 : (.67+.38*sky_energy);
		vec3 outside = mix(mix(ground,sky,clear),opposite,neighbour*.83);
		float sheen = (.411+.26*grazing)*(wet ? 1.19 : 1.);
		emit += outside*sheen*reflectivity*(1.-.27*distant);
	}
	if (!night) {
		float shade = 1.-smoothstep(.0,.61,sunlight)*(1.-shadow);
		float fill = (.16+.31*shade+(wet?.135:0.))*(1.-.42*twilight);
		emit += body*vec3(.812,.88,.995)*fill*sky_energy;
		emit += vec3(.033,.045,.058)*shade+glass*vec3(.045,.065,.074);
	} else {
		// Diffuse light reaches walls from street lamps and the night sky.
		vec3 spill = mix(vec3(.21,.28,.49),vec3(.47,.426,.42),street);
		emit += (body*.33+vec3(.037))*spill;
		emit += glass*vec3(.023,.037,.068);
	}
	float tint = wet ? mix(.825,.97,glass) : 1.;
	// The compatibility renderer already contributes sky and direct specular.
	// Leave headroom in the ceramic cores and the glass tower spandrels.
	float key = 1.-.168*sunlight*(1.-.49*twilight);
	// Occlusion belongs to the sun term. Keep independent colour in the
	// sky bounce, lit interiors, metal mullions and the reflected block.
	float direct = shadow*smoothstep(.0,.37,sunlight);
	ALBEDO = body*recess*tint*key*mix(vec3(1.),vec3(.367,.43,.528),direct);
	EMISSION = emit;
	METALLIC = metal;
	SPECULAR = (.155+.219*reflectivity)*(1.-.47*distant)*(1.-.78*direct);
	ROUGHNESS = clamp((wet ? .70 : .86)-.42*reflectivity+.092*distant,.24,.93);
}
