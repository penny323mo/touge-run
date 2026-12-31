shader_type spatial;
render_mode cull_disabled;
// Tokyo C1. Same texture and lighting bindings as SurveyScenery.ground_material.
// Engineering spans use local metre UVs, independent of the direction of travel.
#include "c1_solar.gdshaderinc"
#include "horizon.gdshaderinc"
uniform sampler2D paving : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D earth : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D crags : filter_linear_mipmap, repeat_enable;
uniform sampler2D deck : source_color, filter_linear_mipmap, repeat_enable;
uniform bool wet;
uniform bool night;
uniform bool lit;
uniform bool urban;
uniform vec3 to_sun;
uniform float sky_energy;
uniform float twilight;
varying vec3 wp;

void vertex() {
	wp = VERTEX;
}

// Suppress highlights smaller than a pixel instead of aliasing around a bend.
float stripe(float d, float radius, float aa) {
	return (1.-smoothstep(max(0.,radius-aa),radius+aa,abs(d)))*min(1.,radius/aa);
}

float repeats(float x, float pitch, float radius, float aa) {
	return stripe(mod(x+.5*pitch,pitch)-.5*pitch,radius,aa);
}

vec3 road_marks(vec3 surface, vec2 uv, vec2 aa, float grit) {
	// At-grade streets have zero UV and use the strips clipped to the DEM.
	// Elevated decks occupy one UV band per whole lane count. UV.x is local
	// chainage. Y is signed transverse distance in nominal 3.4 m lanes.
	float lanes = floor(uv.y/32.+.5);
	float x = uv.y-32.*lanes;
	float s = uv.x;
	float offset = lanes*1.7-abs(x);
	float shoulder = stripe(offset,.097,aa.y);
	float interior = repeats(x+lanes*1.7,3.4,.087,aa.y)*step(.45,offset);
	float dashes = repeats(s,10.,2.22,aa.x);
	float mark = max(shoulder,interior*dashes);
	float wear = repeats(x+lanes*1.7-.86,1.7,.28,aa.y);
	surface *= 1.-.075*wear-.32*repeats(s+.15,37.,.065,aa.x);
	// One lane connectors have a narrow hatched shoulder, leaving the
	// centre clear even where their width tapers down to a closed nose.
	if (lanes<1.5) {
		float hatch = repeats(s+x,3.3,.16,aa.x+aa.y);
		mark = max(mark,hatch*stripe(offset+.28,.18,aa.y)*.82);
	}
	return mix(surface,vec3(.828,.819,.754)*(.89+.16*grit),mark);
}

void fragment() {
	// Corridor furniture and catenary are single thin sheets. Both sides
	// receive light when the camera looks back along the same street.
	if (dot(NORMAL,VIEW)<0.) NORMAL = -NORMAL;
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	int kind = int(round(COLOR.a*255.));
	vec3 tint = COLOR.rgb;
	vec2 coord = kind==5 || kind==4 ? wp.xz : UV;
	vec2 aa = max(.57*fwidth(UV),vec2(.001));
	float graininess = texture(grain,coord*.203).r;
	vec3 aggregate = texture(paving,coord*.274).rgb;
	float flecks = dot(aggregate,vec3(.28,.58,.14));
	vec3 surface = tint*(.785+.40*flecks+.14*graininess);
	float metal = 0.;
	vec3 glow = vec3(0.);
	if (kind==0) {
		if (n.y<-.64) {
			// Recessed steel webs, painted flange edges and cross-bracing.
			float bay = repeats(UV.y+.19,2.25,.214,aa.y);
			float flange = repeats(UV.y+.021,2.25,.042,aa.y);
			float tie = repeats(UV.x,3.85,.107,aa.x);
			float bolt = repeats(UV.x,1.925,.034,aa.x)*flange;
			surface *= .88-.26*bay+.21*tie+.38*flange-.39*bolt;
			metal = .11;
		} else if (abs(n.y)<.55) {
			// Cast parapets have a dirty toe, joints, recessed ties and studs.
			// Teal steel replaces the formwork pattern with vertical web ribs.
			float seam = repeats(UV.x,4.,.014,aa.x);
			if (tint.b>tint.r+.038 || tint.g>tint.r+.072) {
				float stiffener = repeats(UV.x,3.58,.066,aa.x);
				float seam_lip = repeats(UV.x+.063,3.58,.022,aa.x);
				surface *= 1.-.29*stiffener+.264*seam_lip;
				metal = .19;
			} else {
				float tie = repeats(UV.x-.67,1.34,.022,aa.x)*repeats(UV.y-.26,.439,.024,aa.y);
				float foot = stripe(UV.y-.03,.177,aa.y);
				surface *= 1.-.49*seam-.50*tie-.21*foot;
				float tab = repeats(UV.x-2.19,18.,.129,aa.x)*stripe(UV.y-.812,.042,aa.y);
				surface = mix(surface,vec3(.94,.654,.132),tab);
				glow += vec3(.66,.271,.044)*tab*(lit ? .57 : .06);
			}
		}
	} else if (kind==1) {
		float leaf = dot(texture(grass,coord*.163).rgb,vec3(.24,.62,.14));
		// Offset the broad ground-cover patches from the fine blade detail.
		float patchiness = texture(grain,wp.zx*.026+wp.xz*vec2(.015,-.011)).r;
		float bank = smoothstep(.09,.38,1.-n.y);
		float mulch = smoothstep(.48,.78,patchiness+.19*bank-.12*leaf);
		vec3 soil = texture(earth,wp.xz*.119).rgb;
		surface = tint*(.48+.53*leaf+.21*graininess)*(.77+.39*patchiness);
		surface = mix(surface,vec3(.256,.239,.156)*(.65+soil*.58),mulch*.64);
	} else if (kind==2) {
		float strata = texture(crags,coord*.167).r;
		float row = floor(UV.y/.6);
		float joint = max(repeats(UV.y,.60,.018,aa.y),
			repeats(UV.x+.61*mod(row,2.),1.22,.018,aa.x));
		surface *= (.56+.50*strata+.14*graininess)*(1.-.36*joint);
	} else if (kind==3) {
		float joint = max(repeats(UV.x,.66,.011,aa.x),repeats(UV.y,.37,.012,aa.y));
		float course = max(repeats(UV.x,5.28,.048,aa.x),repeats(UV.y,4.44,.048,aa.y));
		surface *= .91-.26*joint-.19*course;
		if (UV.y>1023.) {
			// Kawabata. Two intermittent planting beds flank a diagonal
			// stone inlay. Keep vegetation and paving on one DEM surface.
			float d = UV.y-1024.;
			float along = UV.x+.71*d;
			float inlay = repeats(along,17.2,3.22,aa.x+.71*aa.y);
			float border = repeats(along-3.22,17.2,.129,aa.x+.71*aa.y);
			surface *= mix(vec3(.83,.91,.932),vec3(1.09,1.01,.86),inlay)+.21*border;
			float margin = min(abs(d-2.13)-1.25,abs(d-10.86)-1.02);
			float bed = 1.-smoothstep(-aa.y,aa.y,margin);
			float edge = stripe(margin-.104,.115,aa.y);
			float opening = repeats(UV.x,21.5,1.14,aa.x);
			vec3 leaves = texture(grass,wp.xz*.214).rgb;
			vec3 shrub = vec3(.13,.192,.076)*(.51+.84*leaves+.34*graininess);
			surface = mix(surface,shrub,bed*(1.-opening));
			surface *= 1.-.39*edge*(1.-opening);
		}
	} else if (kind==5) {
		surface = tint*(.84+.34*flecks+.085*graininess);
		if (UV.y>16.) surface = road_marks(surface,UV,aa,graininess);
	} else if (kind==6) {
		// Impact boards have local UVs. Traffic paint and plain red lenses
		// share the material, so keep those colours free of hazard stripes.
		if (tint.r>.948 && tint.g>.58 && tint.g<.71 && tint.b<.17) {
			float bar = repeats(UV.y-.86*UV.x,.485,.117,aa.y+aa.x);
			surface = mix(surface,vec3(.067,.077,.072),bar);
		}
		if (abs(n.y)<.55) glow += surface*(lit ? .38 : .068);
	} else if (kind==7) {
		surface *= .50+.65*texture(earth,coord*.107).rgb;
	}

	float cover = shade_at(wp,n);
	float direct = cover*smoothstep(.0,.45,dot(n,to_sun));
	vec3 energy = mix(vec3(1.),vec3(.456,.534,.634),direct);
	ALBEDO = surface*energy*(wet ? .81 : 1.);
	METALLIC = metal;
	ROUGHNESS = (wet ? .51 : .84)-metal*.62;
	SPECULAR = (wet ? .41 : .22)*(1.-cover*.63);
	EMISSION = glow;
	if (!night) {
		// Pavement bounce is warmer along the lower girder faces. The gap
		// between stiffeners should remain legible in the shadow of a deck.
		float back = 1.-smoothstep(-.2,.47,dot(n,to_sun));
		float under = 1.-smoothstep(-.83,-.21,n.y);
		vec3 bounce = mix(vec3(.76,.852,.958),vec3(.926,.927,.854),under);
		float diffuse = .058+.125*back+.068*cover+.2*under;
		EMISSION += surface*bounce*diffuse*sky_energy;
	} else if (lit && n.y<-.64) {
		EMISSION += surface*vec3(.119,.11,.091);
	}

	if (kind==4) {
		// Slow ripples break the reflected roof silhouette. Bank and under-
		// bridge attenuation are baked at the original survey vertices.
		vec2 a = textureLod(grain,wp.xz*vec2(.027,.148)+vec2(TIME*.007,0.),1.).rg;
		vec2 b = textureLod(grain,wp.zx*vec2(.079,.021)-vec2(0.,TIME*.011),1.4).rg;
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		ray.xz += (a-.5)*.12+(b-.5)*.056;
		ray.y = abs(ray.y)+.051*(graininess-.5);
		ray = normalize(ray);
		vec3 sky = textureLod(deck,sky_uv(ray,to_sun),2.75).rgb;
		sky = sky_radiance(sky,ray,to_sun,twilight)*sky_energy;
		float wall = city_silhouette(wp,ray);
		float fresnel = pow(clamp(1.-dot(NORMAL,VIEW),0.,1.),3.);
		float openness = smoothstep(.115,.344,tint.g);
		vec3 reflection = mix(sky,vec3(.107,.163,.174)*sky_energy,wall*.87);
		ALBEDO = tint*vec3(.38,.47,.448);
		EMISSION = reflection*(.159+.34*fresnel)*(.39+.61*openness)*(.81+.23*a.x);
		ROUGHNESS = .235;
		SPECULAR = .35;
	}
}
