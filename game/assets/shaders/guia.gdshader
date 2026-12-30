shader_type spatial;
render_mode cull_disabled;
#include "guia_light.gdshaderinc"
#include "horizon.gdshaderinc"
uniform sampler2D deck : source_color, filter_linear_mipmap, repeat_enable;
uniform float sky_energy;
uniform float twilight;
uniform sampler2D glass_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glass_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D housing : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lights_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lights_b : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 to_sun;
uniform bool lit;
uniform bool landmark;
uniform bool night;

varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

// A room's back wall is set behind its glass. The visible sliver moves
// with the eye while its lamp and blinds stay in the same bay.
vec3 room_light(vec2 bay, vec3 eye, vec3 outward, float depth) {
	vec2 id = floor(bay);
	vec2 area = fwidth(bay);
	vec3 h = fract(vec3(id.xyx)*vec3(.1031,.1030,.0973));
	h += dot(h,h.yzx + 33.33);
	vec2 occupation = fract((h.xx+h.yz)*h.zy);
	vec2 ray = vec2(dot(eye,vec3(-outward.z,0.,outward.x)),-eye.y);
	vec2 p = fract(bay)-depth*ray/max(.16,abs(dot(eye,outward)));
	vec2 edge = min(p,1.0-p);
	vec2 back = smoothstep(vec2(.015),vec2(.04)+area,edge);
	float shade = smoothstep(.03,.06+area.y,p.y-occupation.x*.49);
	float curtain = smoothstep(.08,.13+area.x,edge.x);
	float lamp = smoothstep(.64,.69,occupation.y);
	float band = .14+.86*back.x*back.y*curtain*shade;
	float blur = smoothstep(.32,.97,max(area.x,area.y));
	return mix(vec3(1.,.59,.31),vec3(.84,.95,1.),step(.75,occupation.x))*mix(lamp*band,.126,blur);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
	float sky = smoothstep(-.1, .38, reflected.y);
	float edge = pow(1.0 - abs(dot(n,VIEW)), 3.0);
	float glint = pow(max(.0,dot(reflected,to_sun)), 70.0);
	vec3 finish = COLOR.rgb;
	float window = .0;
	vec3 lights = vec3(.0);
	// Opaque material tags on the modelled corner. Alpha is not opacity.
	bool shop = !landmark && COLOR.a > .91 && COLOR.a < .94;
	bool curtain = !landmark && COLOR.a >= .94 && COLOR.a < .965;
	bool awning = !landmark && COLOR.a >= .965 && COLOR.a < .99;
	vec3 normal = mat3(INV_VIEW_MATRIX)*n;
	vec3 eye = mat3(INV_VIEW_MATRIX)*VIEW;
	bool limestone = !landmark && COLOR.a > .782 && COLOR.a <= .805;
	bool lettering = !landmark && COLOR.a > .805 && COLOR.a < .835;
	bool room = !landmark && COLOR.a >= .835 && COLOR.a < .88;
	bool relief = !landmark && COLOR.a >= .88 && COLOR.a <= .91;
	if (limestone) {
		// Plinths and solid end walls use dressed stone, not room glazing.
		vec2 f = vec2(dot(wp.xz,vec2(-normal.z,normal.x)),wp.y)/vec2(2.89,1.64);
		vec2 seam = abs(fract(f+.5)-.5);
		vec2 width = fwidth(f);
		vec2 cut = 1.-smoothstep(vec2(.0),width+.009,seam);
		finish *= 1.-.19*max(cut.x,cut.y)*(1.-smoothstep(.13,.6,length(width)));
	} else if (lettering) {
		lights = finish*2.20;
	} else if (room) {
		// Bespoke glazing uses one UV per bay and storey.
		window = .86;
		if (lit) lights = room_light(UV,eye,normal,.20)*1.18;
	} else if (relief) {
		vec2 cell = vec2(dot(wp.xz,vec2(-normal.z,normal.x)),wp.y)/.98;
		vec2 delta = fract(cell)-.5;
		float sized = 1.-smoothstep(.13,.76,length(fwidth(cell)));
		float cap = 1.-smoothstep(.13,.48,length(delta));
		finish *= 1.+sized*(cap*(delta.y*1.32-delta.x*.37)-.16*smoothstep(.43,.49,max(abs(delta.x),abs(delta.y))));
	} else if (curtain || shop) {
		window = .95;
	} else if (landmark) {
		window = step(finish.r * 1.08, finish.b) * .6;
		if (COLOR.a < .5) lights = finish * 1.4;
	} else if (COLOR.a < .92) {
		vec2 uv = UV / vec2(23.0,25.6);
		bool tower = COLOR.a < .7;
		vec3 face;
		if (COLOR.a < .4) {
			face = texture(glass_a,uv).rgb;
			if (lit) lights = texture(lights_a,uv).rgb;
		} else if (tower) {
			face = texture(glass_b,uv).rgb;
			if (lit) lights = texture(lights_b,uv).rgb;
		} else {
			// The light part of this 14 by 8 atlas is the concrete
			// spandrel. It must not glow at night or mirror the sky.
			face = texture(housing,uv).rgb;
			float clear = 1.-smoothstep(.19,.44,face.g);
			if (lit) lights = clear*room_light(uv*vec2(14.,8.),eye,normal,.37)*.66;
			face *= mix(vec3(.85,.82,.77),vec3(.70,.95,1.09),clear);
		}
		window = tower ? clamp(.45 + 1.5*(face.b-face.r),.02,.92) : .81*(1.-smoothstep(.16,.39,face.g));
		finish = face * (.56 + finish*.72);
		finish *= .79+.21*smoothstep(.0, .32, UV.y);
	}
	float cover, height;
	vec3 lamps;
	vec3 irradiance = city_irradiance(wp,normal,cover,height,lamps);
	float soffit = 1.0-smoothstep(-.9,-.12,normal.y);
	float facing = smoothstep(-.05,.75,dot(normal,to_sun));
	float top = smoothstep(0.,28.,height);
	vec3 wall = finish * (1.0-.36*soffit);
	ALBEDO = wall * irradiance;
	// The shared wide headlamp illuminates upper floors at a grazing
	// angle. Taper its response above street level on vertical walls.
	// Limit the hotel forecourt response to its block. A smooth
	// transition on the approaches keeps the next corner and the
	// hill-side walls on their normal lighting model.
	float frontage = 0.0;
	if (night && !landmark) {
		vec2 inward = smoothstep(vec2(66.,-526.),vec2(176.,-442.),wp.xz);
		vec2 outward = 1.-smoothstep(vec2(339.,-260.),vec2(420.,-201.),wp.xz);
		frontage = inward.x*inward.y*outward.x*outward.y;
		float spill = mix(.73,.866,smoothstep(.23,3.75,height));
		ALBEDO *= 1.0-(1.0-abs(normal.y))*spill*frontage;
	}
	ROUGHNESS = .8-.52*window;
	SPECULAR = .23+.31*window;
	EMISSION = wall * ((night ? .035 : .104)*irradiance + lamps*.74);
	if (lit) EMISSION += lights * (night ? .66 : .29);
	// Diffuse courtyard bounce under the covered hotel face. Preserve
	// the dark soffits, and let the street lamps take over at night.
	if (night && !landmark) {
		vec3 evening = mix(vec3(.115,.072,.027),vec3(.041,.068,.135),smoothstep(4.,12.,height));
		EMISSION += wall*evening*(1.-soffit)*frontage;
	}
	if (!night && (limestone || relief || lettering)) {
		vec3 sandy = vec3(.32,.225,.128);
		EMISSION += wall*sandy*(.7+.30*cover)*(1.-soffit)*min(1.,sky_energy);
	}
	if (awning) {
		// Back-light through the taut membrane between steel purlins.
		vec2 bay = vec2((wp.x+643.)/1.75,(wp.z+287.)/2.);
		vec2 rib = abs(fract(bay+.5)-.5);
		float seam = 1.-smoothstep(.002,.01+min(.12,length(fwidth(bay))),min(rib.x,rib.y));
		float fabric = 1.0-.31*seam-.11*abs(fract(bay.y)-.5);
		EMISSION += vec3(.82,.386,.029)*(night ? .10 : (.91-.23*cover))*fabric;
	}
	if (window>.015) {
		// Carry the viewing direction through the wet road, car and tower
		// glazing. Silhouettes belong to the facing block, not this wall.
		vec4 opposite = textureLod(city_roofs,city_coord(wp.xz+reflected.xz*27.0),0.);
		float obstruction = smoothstep(-1.,3.,opposite.r*200.-wp.y-reflected.y*27.)*step(.01,opposite.r);
		float opening = (1.0-obstruction)*smoothstep(-.29,.24,reflected.y+.17*top);
		vec3 bank = textureLod(deck,sky_uv(reflected,to_sun),3.1).rgb;
		vec3 outside = sky_radiance(bank,reflected,to_sun,twilight)*sky_energy;
		vec3 block = mix(vec3(.064,.106,.153),vec3(.214,.174,.138),opposite.g);
		vec3 colour = mix(block,outside,opening);
		if (shop) {
			float interior = smoothstep(2.85,3.6,wp.y)*(1.-smoothstep(5.32,5.78,wp.y));
			float street_band = 1.0-smoothstep(.05,.25,abs(reflected.y-.06));
			float lobby = .70+.30*sin(wp.x*.85+wp.z*1.42);
			EMISSION += vec3(.86,.488,.179)*interior*lobby*(lit?.69:.14);
			EMISSION += vec3(.15,.21,.26)*street_band*sky_energy;
		} else if (curtain) {
			float sheen = (.13+.33*(1.-abs(dot(VIEW,n))))*(night?.28:1.);
			EMISSION += colour*sheen;
		}
		if (night) {
			EMISSION += window * (.016+.122*edge)*colour;
		} else {
			EMISSION += window * colour * (.14+.34*edge+.097*sky);
			EMISSION += vec3(1.,.81,.52)*glint*window*.53*(1.-cover)*facing;
		}
	}
}
