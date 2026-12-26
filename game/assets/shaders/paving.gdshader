shader_type spatial;
#include "street_profile.gdshaderinc"
#include "shop_light.gdshaderinc"
uniform sampler2D street_light : filter_linear, repeat_disable;
uniform int street_sun = 0;
uniform bool baked_sun = false;
uniform bool night = false;
uniform sampler2D shop_spill : filter_linear, repeat_disable;
uniform float shop_level = 0.0;
uniform sampler2D paving : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dapple : filter_linear_mipmap, repeat_enable;
uniform bool wet = false;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 point = parcel_uv(wp.xz);
	vec4 street = texture(street_light, point);
	vec4 profile = texture(street_roofs, point);
	float occlusion = street.r;
	float sun = (street_sun == 1 ? street.g : (street_sun == 2 ? street.b : street.a));
	float blocked = street_sun == 0 || !baked_sun ? 0.0 : sun;
	float radius = profile.b * 32.0;
	float kerb = 1.0 - smoothstep(4.80,5.32,radius);
	float band = smoothstep(5.37,5.49,radius) - smoothstep(5.81,5.92,radius);
	float grain = texture(paving, wp.xz*.245).r;
	float tarnish = texture(dapple, wp.xz*.037).r;
	// Cut limestone flags and staggered narrow pavers next to the curb.
	vec2 tile = wp.xz * mix(vec2(.82,1.23),vec2(2.3,4.6),band);
	vec2 aa = max(vec2(.008),fwidth(tile));
	tile.x += .5 * mod(floor(tile.y), 2.0);
	vec2 edge = abs(fract(tile+.5)-.5);
	vec2 seam = 1.0 - smoothstep(vec2(.004), vec2(.012)+aa,edge);
	float joint = max(seam.x,seam.y) * (1.0-smoothstep(.07,.39,max(aa.x,aa.y)));
	float variation = fract(dot(floor(tile),vec2(.337,.612))) - .5;
	vec3 stone = vec3(.48,.463,.432) * (.71 + .68*grain + .12*variation + .22*tarnish);
	stone = mix(stone,stone * vec3(1.12,.77,.52),band*.91);
	stone *= 1.0 - .29*joint - .32*kerb;
	// A cut-stone border follows the sidewalk. Past the border, quieter
	// bands of setts lead into the public squares and side streets.
	float margin = smoothstep(8.02,8.13,radius)-smoothstep(8.4,8.49,radius);
	float square = smoothstep(8.45,8.52,radius);
	vec3 base = mix(stone,stone*vec3(.68,.732,.76),square);
	base *= 1.0 - .37*margin;
	// Tree grilles are fixed to the surveyed trunks, away from the curb.
	float bed = smoothstep(.87,.97,profile.a) * smoothstep(5.93,6.37,radius);
	vec2 mat = wp.xz * 2.74;
	float slots = smoothstep(.28,.36,abs(fract(mat.y)-.5));
	base = mix(base,vec3(.123,.108,.077)*(.68+slots*.34),bed*.62);

	base *= 1.0 - vec3(.49,.445,.36)*blocked;
	base *= 1.0 - .65*occlusion;
	ALBEDO = base*(wet ? .75 : 1.0);
	ROUGHNESS = mix(wet ? .39 : .86, .99, max(joint,bed));
	SPECULAR = wet ? .39 : .17;
	EMISSION = base*(night ? vec3(.067,.065,.082) : vec3(.018,.024,.036));
	if (lamp_return.r > 0.) {
		EMISSION += lamp_wash(point,wp.y) * base * (.86-.31*bed-.22*joint);
	}
	if (shop_level > 0.0) {
		vec3 pool = texture(shop_spill,point).rgb;
		float light = shop_level * smoothstep(5.26,5.92,radius);
		// The dark recessed joints and tree wells break up a light
		// patch. A water film catches more at a shallow angle.
		float sheen = wet ? .33+.45*tarnish : .0;
		EMISSION += pool * base * (1.45+sheen) * (1.0-.54*bed-.32*joint) * light;
	}
}
