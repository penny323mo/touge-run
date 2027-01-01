shader_type spatial;
render_mode cull_disabled;
#include "guia_light.gdshaderinc"
#include "horizon.gdshaderinc"

uniform sampler2D deck : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 to_sun;
uniform float twilight;
uniform float sky_energy;
uniform bool night;
uniform bool wet;
uniform bool lit;
uniform bool harbour_lamps;
varying vec3 wp;

void vertex() {
	wp = VERTEX;
}

// Look back through the same two blocks as the driver. The height field
// shuts out the sky when the glazing faces the shops across the carriageway.
vec3 street_image(vec3 ray, float edge) {
	vec3 sky = sky_radiance(textureLod(deck,sky_uv(ray,to_sun),2.7).rgb,ray,to_sun,twilight);
	float wall = 0.;
	float sunlit = 0.;
	if (city_uv.z > 0.) {
		for (int i = 0; i < 2; i++) {
			float d = 26.+float(i)*18.;
			vec4 roof = textureLod(city_roofs,city_coord(wp.xz+ray.xz*d),0.);
			float across = smoothstep(-1.5,3.,roof.r*200.-wp.y-ray.y*d)*step(.012,roof.r);
			wall = max(wall,across);
			sunlit = max(sunlit,roof.g*across);
		}
	}
	vec3 land = mix(vec3(.049,.066,.085),vec3(.177,.181,.19),sunlit)*(night ? .23 : sky_energy);
	float opening = smoothstep(-.12,.23,ray.y)*(1.-wall);
	return mix(land,sky*sky_energy,opening)*(.28+.65*edge);
}

void fragment() {
	vec3 view = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	if (dot(n,view)<0.) {
		n = -n;
		NORMAL = -NORMAL;
	}
	int part = int(COLOR.a*255.+.5);
	vec3 finish = COLOR.rgb;
	vec3 shine = vec3(0.);
	vec2 size = max(vec2(.0001),fwidth(UV));
	float edge = 1.-clamp(dot(n,view),0.,1.);
	edge *= edge*edge;
	float low = smoothstep(.05,.86,UV.y);
	float cover = 0., h = 0.;
	vec3 lamps = vec3(0.), light = vec3(1.);
	if (city_uv.z>0.) {
		light = city_irradiance(wp,vec3(0.,1.,0.),cover,h,lamps);
		if (harbour_lamps && night) lamps += textureLod(city_lamps,city_coord(wp.xz),0.).gba;
	}

	// A shallow interior behind the tinted glass. Only the glazing and
	// body clear coat need panorama reads. UV is length and local height.
	bool pane = part == 2 || part == 9;
	bool enamel = part == 0;
	float gloss = 0.;
	if (pane || enamel || part == 4) {
		vec3 ray = reflect(-view,n);
		gloss = pane ? .86 : (part == 4 ? .53 : .24);
		shine += street_image(ray,edge)*gloss;
	}
	if (pane) {
		float top = step(2.55,UV.y);
		float y = UV.y-1.99*top;
		float length_m = UV.x+.23*dot(view.xz,vec2(.67817,-.73491));
		float screen = abs(fract(length_m/.927)-.5);
		float fading = 1.-smoothstep(.10,.56,size.x);
		float seats = 1.-smoothstep(.3,.42,screen);
		float headrest = 1.-smoothstep(1.52,1.56,y+.16*screen);
		float aisle = smoothstep(1.36,1.83,y)*(1.-smoothstep(2.15,2.24,y));
		float cabin = 1.-(.27+.44*fading)*seats*headrest;
		// Keep the headrests between the viewer and the back window.
		// Treat the upper tinted windscreen as a sheltered deck.
		float brow = smoothstep(2.02,2.25,y);
		shine *= (.40+.60*cabin)*(1.-.42*brow);
		finish *= (.46+.41*aisle)*cabin;
		shine += vec3(.041,.071,.083)*cabin*aisle*(night ? .25 : sky_energy);
		if (lit) {
			float strip = 1.-smoothstep(.027,.055+size.y,abs(y-2.108));
			shine += vec3(.96,.74,.405)*(.039+.22*aisle+.64*strip*.055/(.055+size.y))*cabin;
		}
	} else if (part == 8) {
		float grooves = cos(UV.y*96.)*(1.-smoothstep(.013,.049,size.y));
		finish *= .61+.37*grooves;
	} else if (part == 5 || part == 7 || part == 10) {
		float power = part == 5 ? 1.35 : (lit ? (part == 10 ? 1.52 : .82) : .20);
		shine += finish*power;
	}
	float back = 1.-smoothstep(-.25,.55,dot(to_sun,n));
	vec3 spill = night ? vec3(.081,.116,.175) : sky_energy*vec3(.81,.88,.96)*(.109+.19*back);
	shine += finish*(lamps+spill)*(.64+.36*low)*(.74+.26*n.y);
	ALBEDO = finish*light*(.68+.32*low);
	EMISSION = shine;
	METALLIC = part == 4 ? .55 : 0.;
	ROUGHNESS = (part == 1 || part == 3 || part == 6) ? .82 : mix(wet ? .39 : .55,.125,gloss);
	SPECULAR = .17+.36*gloss;
}
