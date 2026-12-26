shader_type spatial;
#include "street_beam.gdshaderinc"
// One material follows the solids in tools/art/district/shops.h. Uniform
// shop scale allows the weaving, slats and shutter to read in metres.
uniform bool night;
varying vec3 p;
void vertex() { p = VERTEX*5.2+vec3(0.0,2.6,.7); }

void fragment() {
	float part = round(UV2.x);
	float cavity = UV2.y * mix(.58,1.0,smoothstep(.07,.58,p.y));
	vec3 pigment = COLOR.rgb;
	vec3 base = vec3(.303,.284,.244);
	vec3 glow = vec3(0.0);
	float metal = 0.0;
	float polish = .0;
	float aa = max(fwidth(p.y),.001);
	if(part == 1.0) {
		float stripe = smoothstep(0.,.04,.166-abs(fract(p.x*1.86)-.5));
		stripe = mix(stripe,.32,smoothstep(.13,.46,fwidth(p.x)));
		base = mix(pigment,vec3(.79,.705,.52),stripe);
		base *= mix(.72,1.0,smoothstep(2.36,2.51,p.y));
	} else if(part == 3.0) {
		base = vec3(.764,.671,.47);
	} else if(part == 4.0) {
		base = mix(vec3(.095,.089,.078),vec3(.26,.226,.189),step(.2,p.z));
	} else if(part == 5.0) {
		base = vec3(.075,.238,.206);
		metal = .36;
	} else if(part == 6.0) {
		base = vec3(.055,.062,.068);
		metal = .44;
	} else if(part == 10.0) {
		float groove=.6+.4*smoothstep(.16,.31,fract(p.y*16.67));
		base=vec3(.024,.026,.028)*mix(groove,.83,smoothstep(.022,.064,aa));
	} else if(part == 11.0) {
		float band = fract(p.y*8.6);
		base = vec3(.334,.352,.34)*mix(.66+.34*smoothstep(.08,.35,band),.82,smoothstep(.035,.104,aa));
		metal = .31;
	} else if(part == 12.0) {
		base = pigment*(.823+.12*cos(p.x*8.0));
		vec2 crest = vec2(fract(p.x/.517+.5)*.517-.259,p.y-2.286);
		float motif = 1.0-smoothstep(.017,.028,abs(length(crest)-.109));
		base = mix(base,vec3(.743,.61,.39),motif*(1.0-smoothstep(.02,.12,aa)));
	} else if(part == 13.0) {
		base = vec3(.04,.065,.054);
		float chalk = smoothstep(.67,.85,fract(p.y*7.31))*smoothstep(.0,.11,cos(p.x*27.0+p.y*7.5));
		base += vec3(.54,.51,.47)*chalk*(1.0-smoothstep(.044,.088,aa));
	} else if(part == 14.0) {
		float timber = .83 + .14*cos(p.y*22.0+sin(p.x*3.0));
		base = vec3(.327,.125,.052)*timber;
		polish = .29;
	} else if(part == 15.0) {
		base = mix(vec3(.046), vec3(.88,.41,.076),step(.5,fract((p.y-p.x)*3.18)));
	} else if(part == 16.0) {
		float seam = 1.0-smoothstep(.075,.15,fract(p.y*10.7));
		base = vec3(.805,.247,.084);
		glow = vec3(1.0,.302,.061)*(.91-.53*seam)*(night?2.6:1.25);
	}
	ALBEDO = base*cavity;
	METALLIC = metal;
	ROUGHNESS = .85 - metal*.83 - polish;
	EMISSION = glow + base*cavity*vec3(.129,.108,.086)*(night ? 1.17 : .81);
}
