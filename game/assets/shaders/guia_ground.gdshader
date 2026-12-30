shader_type spatial;
#include "guia_light.gdshaderinc"
uniform sampler2D land_use : filter_linear_mipmap, repeat_disable;
uniform sampler2D paving : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lawn : source_color, filter_linear_mipmap, repeat_enable;
uniform bool wet;
varying vec3 wp;
void vertex() {
	wp = VERTEX;
}
void fragment() {
	vec3 plan = texture(land_use,(wp.xz+vec2(1400.,2200.))/vec2(3500.,2800.)).rgb;
	vec3 grass = texture(lawn, wp.xz*.146).rgb;
	vec3 stone = texture(paving,wp.xz*.188).rgb;
	float green = max(plan.g, COLOR.a*.9*(1.-plan.r));
	vec3 surface = mix(stone*.68,vec3(.077,.081,.087)+stone*.12,plan.r);
	surface = mix(surface,grass*vec3(.61,.82,.42),green);
	float cover, height;
	vec3 lamps;
	vec3 light = city_irradiance(wp,vec3(0.,1.,0.),cover,height,lamps);
	ALBEDO = mix(surface * light,vec3(.081,.192,.212),plan.b);
	EMISSION = surface * lamps*.45;
	SPECULAR = (wet ? .42 : .28)*(1.-cover*.85);
	ROUGHNESS = mix(wet?.46:.81,.19,plan.b);
}
