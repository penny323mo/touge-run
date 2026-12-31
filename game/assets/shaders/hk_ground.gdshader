shader_type spatial;
render_mode cull_disabled;
#include "guia_light.gdshaderinc"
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

void fragment() {
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	int kind = int(round(COLOR.a*255.));
	vec2 p = wp.xz;
	// Weight the two cut faces separately. A projected planar texture
	// stretches into vertical streaks on the steep granite cuttings.
	vec2 oblique = urban ? p : UV;
	float shelter = texture(grain,p*.0084).r;
	float micro = texture(grain,oblique*.099).r;
	vec3 tint = COLOR.rgb;
	vec3 stone = texture(paving,oblique*.23).rgb;
	vec3 grassland = texture(grass,oblique*.175).rgb;
	vec3 dirt = texture(earth,oblique*.107).rgb;
	vec3 surface = tint*(.61+.86*stone);
	if (kind == 1 || kind == 2) {
		float slope = 1.-smoothstep(.2,.74,n.y);
		float detail = dot(grassland,vec3(.24,.62,.14));
		float canopy = texture(grain,p*.043+vec2(.52,.25)).r;
		vec2 strata = texture(crags,oblique*.069+vec2(0.,wp.y*.023)).rg;
		float shadow = .76+.23*shelter+.14*strata.g;
		vec3 grass_tone = tint*vec3(.92,.91,1.02)*(.31+detail*.64+.19*micro);
		float lichen = smoothstep(.31,.76,.34*micro+.44*strata.g+.22*shelter);
		vec3 granite = mix(tint*vec3(.72,.77,.72),tint*vec3(.41,.53,.34),lichen);
		granite *= (.34+.32*dirt+.34*strata.r)*(.71+.32*stone);
		surface = mix(grass_tone,granite,kind==2 ? .91 : .52*slope)*shadow;
		vec3 distant = tint*(.27+.24*canopy+.11*micro+.073*strata.r)*vec3(.81,.89,1.13);
		surface = mix(surface,distant,smoothstep(104.,357.,-VERTEX.z));
	} else if (kind == 7) {
		surface = tint*(.21+.63*dirt+.19*micro)*(.74+.31*stone);
	} else if (kind == 3) {
		vec2 seam = abs(fract(p*vec2(1.65,2.6))-.5);
		vec2 aa = max(fwidth(p)*vec2(1.65,2.6),vec2(.005));
		vec2 joint = smoothstep(.48-aa,.49+aa,seam)*(.025/(.025+aa));
		surface *= .98-.42*max(joint.x,joint.y);
	} else if (kind == 5) {
		surface *= .71+.24*micro;
	}
	float cover=0., height=0.;
	vec3 lamps=vec3(0.);
	vec3 energy = vec3(1.);
	if (city_uv.z>0.) energy = city_irradiance(wp,n,cover,height,lamps);
	ALBEDO = surface * energy * (wet ? .79 : 1.) * (kind==0 || kind==3 ? .68 : 1.);
	EMISSION = surface*lamps*.45;
	// Even in direct leaf shadow the bank receives diffuse sky and ground bounce.
	if (!night) {
		float back = 1.-smoothstep(-.19,.49,dot(n,to_sun));
		if (!urban) {
			vec3 diffuse = mix(surface,sqrt(max(surface,vec3(0.))),.41);
			float sky_view = .72+.28*smoothstep(-.28,.72,n.y);
			EMISSION += diffuse*vec3(.40,.46,.52)*(.43+.81*back)*sky_view*sky_energy;
		}
		else
			EMISSION += surface*vec3(.088,.102,.122)*(.48+.56*cover)*sky_energy;
	}
	SPECULAR = (wet ? .39 : .21)*(1.-cover*.76);
	ROUGHNESS = wet ? .51 : .85;
	if (kind==4) {
		vec2 waves = textureLod(grain,p*vec2(.022,.103)+vec2(TIME*.015,0.),1.).rg;
		ray.xz += (waves-.5)*.11;
		ray.y = abs(ray.y)+.052*(micro-.5);
		vec3 bank = textureLod(deck,sky_uv(normalize(ray),to_sun),2.7).rgb;
		vec3 sky = sky_radiance(bank,normalize(ray),to_sun,twilight)*sky_energy;
		ALBEDO = tint*.46;
		EMISSION = sky*(.14+.32*pow(1.-max(0.,dot(NORMAL,VIEW)),3.))*(.58+.71*micro);
		ROUGHNESS = .24;
		SPECULAR = .36;
	}
}
