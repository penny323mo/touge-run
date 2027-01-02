shader_type spatial;
render_mode cull_disabled;
#include "guia_light.gdshaderinc"
#include "horizon.gdshaderinc"
#include "salisbury.gdshaderinc"
#include "twisk.gdshaderinc"
uniform sampler2D paving : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D earth : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D crags : filter_linear_mipmap, repeat_enable;
uniform sampler2D deck : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D carriageway : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 asphalt_tint = vec3(1.);
uniform bool wet;
uniform bool night;
uniform bool lit;
uniform bool urban;
uniform bool harbour_lamps = false;
uniform float rain_sheet = 0.;
uniform vec3 to_sun;
uniform float sky_energy;
uniform float twilight;
varying vec3 wp;

void vertex() {
	wp = VERTEX;
}

// The tarmac outside the barriers and the adjacent paving see the same
// wet sky. Use the roof and tree field to occlude it, and the lamp map
// where the reflected ray approaches a doorway. No reflected viewport.
vec3 street_sheen(vec3 ray, vec3 point, float grit, float polish, float graze) {
	vec2 slip = vec2(-ray.z,ray.x)*(grit-.5);
	vec3 reflected = normalize(ray+vec3(.12*slip.x,.075*(grit-.5),.12*slip.y));
	vec2 reach = city_coord(point.xz + reflected.xz*18.);
	vec4 horizon = textureLod(city_roofs,reach,0.);
	float above = point.y + max(0.,reflected.y)*18.;
	float wall = smoothstep(.0,1.8,200.*horizon.r-above);
	float shade = horizon.a*(1.-smoothstep(2.,8.,above-horizon.b*127.5));
	vec3 sky = textureLod(deck,sky_uv(reflected,to_sun),4.6-1.7*polish).rgb;
	sky = sky_radiance(sky,reflected,to_sun,twilight) * sky_energy;
	vec4 head = textureLod(city_lamps,reach,0.);
	vec3 storefront = mix(vec3(.042,.064,.108),vec3(.116,.077,.048),horizon.g);
	vec3 ceiling = mix(sky,storefront,wall)*(1.-.72*shade);
	vec3 light = head.gba*.77 + head.r*lamp_tint*.58*(1.-wall);
	float film = (.19+.48*polish)*(.37+.63*graze*graze);
	return (ceiling+light)*film*(.58+.74*grit);
}

void fragment() {
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	int kind = int(round(COLOR.a*255.));
	vec2 p = wp.xz;
	// Grass and exposed rock share a world footprint on Twisk. The UVs
	// on these two faces carry the exposure and mesh masks instead.
	bool hillside = !urban && (kind == 1 || kind == 2);
	vec2 oblique = hillside ? p + wp.y*vec2(.31,-.74) : p;
	float shelter = texture(grain,p*.0084).r;
	float micro = texture(grain,oblique*.099).r;
	vec3 tint = COLOR.rgb;
	vec3 stone = texture(paving,oblique*.23).rgb;
	vec3 grassland = texture(grass,oblique*.175).rgb;
	vec3 dirt = texture(earth,oblique*.107).rgb;
	vec3 surface = tint*(.61+.86*stone);
	vec2 aggregate_uv = p*.2;
	vec2 aggregate_x = dFdx(aggregate_uv);
	vec2 aggregate_y = dFdy(aggregate_uv);
	float asphalt_share = 1.;
	if (hillside) {
		surface = twisk_slope(wp,tint,UV,-VERTEX.z,shelter,micro,grassland,dirt,n);
		NORMAL = mat3(VIEW_MATRIX)*n;
	} else if (kind == 1 || kind == 2) {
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
	} else if (urban && (kind == 5 || kind == 8)) {
		// Both road paint and asphalt share the aggregate. Clip the
		// contrast of distant narrow dashes before they become subpixel.
		vec3 aggregate = textureGrad(carriageway,aggregate_uv,aggregate_x,aggregate_y).rgb;
		surface = salisbury_asphalt(asphalt_tint*aggregate*(.71+.28*micro),aggregate.g,micro);
		if (kind == 8) {
			float legible = 1.-smoothstep(.029,.135,max(length(aggregate_x),length(aggregate_y)));
			surface = mix(surface,tint*(.64+.31*micro),legible);
			asphalt_share = 1.-legible;
		}
	} else if (kind == 9) {
		// A precast bevel separates the public road from the median.
		surface = tint*(.52+.35*stone)*(.78+.22*micro);
	} else if (kind == 5) {
		surface *= .71+.24*micro;
	}
	float cover=0., height=0.;
	vec3 lamps=vec3(0.);
	vec3 energy = vec3(1.);
	if (city_uv.z>0.) energy = city_irradiance(wp,n,cover,height,lamps);
	// Distant paint must fade into the same lit surface as its substrate.
	bool open_asphalt = urban && (kind == 5 || kind == 8) && !night && !wet;
	if (open_asphalt) energy = mix(energy,salisbury_daylight(energy,cover),asphalt_share);
	ALBEDO = surface * energy * (wet ? .79 : 1.) * (kind==0 || kind==3 ? .68 : 1.);
	EMISSION = surface*lamps*.45;
	if (harbour_lamps && (kind == 3 || kind == 0)) {
		// Paving receives the same local fixtures and colour as tree bark.
		// Skip the seawater, carriageways and unlit areas inland.
		vec3 shops = textureLod(city_lamps,city_coord(wp.xz),0.).gba;
		vec3 wash = lamps + shops;
		vec3 sheen = wet ? vec3(.25,.204,.139) : vec3(.091);
		float grazing = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
		EMISSION += surface*wash*.74
				+ wash*sheen*grazing*grazing;
	}
	if (open_asphalt) {
		float falloff = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
		EMISSION += asphalt_share*salisbury_sky(surface,sky_energy,twilight,falloff*falloff*falloff,cover);
	}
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
	if (rain_sheet > .0 && (kind==0 || kind==3 || kind==5 || kind==8)) {
		// The same low-frequency basin and water line as the race lane.
		// Paint and paving hold less standing water than worn asphalt.
		vec2 uv = p*.021+vec2(.13,.71);
		float basin = .65*textureLod(grain,uv,0.).r+.35*shelter;
		float water = smoothstep(1.-rain_sheet,1.13-rain_sheet,basin+.064*(micro-.5));
		float graze = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
		float asphalt = kind==5 || kind==8 ? asphalt_share : .42;
		float polish = water*asphalt;
		ALBEDO *= 1.-.26*polish;
		ROUGHNESS = mix(ROUGHNESS,.21,polish);
		EMISSION += street_sheen(ray,wp,micro,polish,graze)*(.55+.45*asphalt);
	}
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
