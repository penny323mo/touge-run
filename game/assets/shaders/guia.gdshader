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
	if (curtain || shop) {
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
			face = texture(housing,uv * 1.35).rgb;
			if (lit) lights = smoothstep(.47,.84,face) * vec3(.88,.59,.25);
		}
		window = clamp(.45 + 1.5*(face.b-face.r), .02, .92);
		finish = face * (.56 + finish*.72);
		finish *= .79+.21*smoothstep(.0, .32, UV.y);
	}
	vec3 normal = mat3(INV_VIEW_MATRIX)*n;
	float cover, height;
	vec3 lamps;
	vec3 irradiance = city_irradiance(wp,normal,cover,height,lamps);
	float soffit = 1.0-smoothstep(-.9,-.12,normal.y);
	float facing = smoothstep(-.05,.75,dot(normal,to_sun));
	float top = smoothstep(0.,28.,height);
	vec3 wall = finish * (1.0-.36*soffit);
	ALBEDO = wall * irradiance;
	ROUGHNESS = .8-.52*window;
	SPECULAR = .23+.31*window;
	EMISSION = wall * ((night ? .035 : .104)*irradiance + lamps*.74);
	if (lit) EMISSION += lights * (night ? .66 : .29);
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
			EMISSION += vec3(.86,.488,.179)*interior*(lit?.52:.091);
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
