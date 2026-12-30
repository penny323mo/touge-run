shader_type spatial;
render_mode cull_disabled;
#include "guia_light.gdshaderinc"

// Both the concrete on the outside and flat paint on the inside use the
// forward lap's station. The wall wrap follows the oblique painted bands.
uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform bool wet;
uniform bool night;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	n = dot(n,VIEW) < .0 ? -n : n;
	NORMAL = n;
	vec3 world_n = mat3(INV_VIEW_MATRIX)*n;
	float cover, height;
	vec3 lamps;
	vec3 light = city_irradiance(wp,world_n,cover,height,lamps);
	float upright = 1.0-smoothstep(.16,.73,abs(world_n.y));
	float s = UV.x;
	float h = UV.y;
	float blur = max(.006,fwidth(s));
	vec2 face = vec2(s*.37,h*.63);
	float pores = texture(aggregate,face).g;
	float soot = texture(grain, vec2(s*.014+.4,h*1.8)).r;
	float curb = texture(aggregate, wp.xz*.48).g;
	float fleck = mix(curb,pores,upright);
	float joint = abs(fract(s*.25+.5)-.5)*4.;
	float gap = 1.0-smoothstep(.0,.016+blur,joint);
	float filter_near = 1.0-smoothstep(.065,.36,blur);
	float stain = smoothstep(.48,.72,soot)*(1.0-smoothstep(.1,.24,abs(h-.315)));
	float scrape = (1.0-smoothstep(.0,.04,abs(h-.41+.08*pores))) * smoothstep(.31,.67,soot);
	float tyre = upright*(.41*stain+.23*scrape)*filter_near;
	float edge = 1.0-smoothstep(.0,.33,h);
	float occlusion = 1.0 - upright*(.35*edge+.34*gap*filter_near);
	float coverage = smoothstep(.10,.41,fleck)*.23+.74;
	vec3 stone = mix(vec3(.32,.31,.27), COLOR.rgb,coverage);
	stone *= (.63+.52*fleck+.15*soot)*occlusion*(1.0-tyre);
	ALBEDO = stone*light*(wet?.8:1.);
	SPECULAR = (wet?.51:.29)*(1.0-.75*cover);
	ROUGHNESS = (wet?.31:.68)+.15*pores;
	// The exposed top picks up the sun directly. The inward face gets
	// a broad return from the road, including when the stand is in shade.
	vec3 fill = mix(vec3(.064,.078,.099),vec3(.355,.339,.32),upright);
	EMISSION = stone*(fill*(night?.22:1.)+lamps*.7)*occlusion;
}
