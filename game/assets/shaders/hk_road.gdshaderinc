// See tools/hk/markings.py. Only one of these images is fetched for a race.
// Station and X always refer to the same physical lane in both directions.
uniform sampler2D hk_ink : filter_linear_mipmap_anisotropic, repeat_disable;

float hk_line(float distance_m, float radius, float aa) {
	float f = max(aa,.004);
	return (1.-smoothstep(max(0.,radius-f),radius+f,abs(distance_m)))*min(1.,1.4*radius/f);
}

// Painted junctions and pedestrian crossings use XZ surveyed on the upper
// street only. Every occupied 4 m section has a 4 texel gutter. The
// sparse table avoids sampling a large empty texture along the straights.
vec2 hk_junction(float x,float s,float dx,float ds) {
	int block = int(floor(s*.25));
	vec2 tile = round(texelFetch(hk_ink,ivec2(block,0),0).rg*255.);
	if (tile.x<.5) return vec2(0.);
	vec2 patch = (tile-1.)*vec2(328.,88.)+vec2(164.+x*20.,12.+mod(s,4.)*20.);
	patch /= vec2(textureSize(hk_ink,0));
	float level = clamp(log2(max(dx*28.,ds*20.)),0.,2.);
	return textureLod(hk_ink,patch,level).rg;
}

vec4 hk_section(float s) {
	int m = int(floor(s));
	return round(texelFetch(hk_ink,ivec2(m%1024,m/1024),0)*255.);
}

float twisk_warning(vec4 record,float x,float s,float w,float dx,float ds) {
	float sign_x = x<0. ? 1. : -1.;
	float stamp = x<0. ? record.b : record.a;
	float along = sign_x*((stamp-128.)/32.+fract(s));
	vec2 letter = vec2((x*sign_x+w*.50)/2.12+.5,along/4.7+.5);
	if (stamp<.5 || any(lessThan(letter,vec2(0.))) || any(greaterThan(letter,vec2(1.)))) return 0.;
	vec2 uv = (letter*vec2(128.,256.)+vec2(0.,32.))/vec2(1024.,288.);
	float lod = clamp(log2(max(dx*88.,ds*44.)),0.,5.);
	float glyph = textureLod(hk_ink,uv,lod).r;
	return glyph*(1.-smoothstep(.43,1.43,ds));
}

vec2 twisk_lines(vec4 record, float x, float s, float w, float dx, float ds) {
	int type = int(record.r)%8;
	float l = hk_line(x+.116,.059,dx);
	float r = hk_line(x-.116,.059,dx);
	float breaks = hk_line(mod(s+4.,8.)-4.,1.5,ds*.51);
	float central = 0.;
	if (type>=1 && type<=3) {
		central = max(l*(type==3 ? breaks : 1.),r*(type==2 ? breaks : 1.));
	} else if (type>=4) {
		float warning = hk_line(mod(s+3.,6.)-3.,2.,ds*.51);
		central = hk_line(x,.055,dx)*(type==4 ? breaks : warning);
	}
	int outer = int(record.r)/(x<0. ? 16 : 64)%4;
	float strip = hk_line(abs(x)-w+.35,.06,dx);
	float edge = outer==2 ? strip*hk_line(mod(s+.8,1.6)-.8,.42,ds*.5) : (outer==1 ? strip : 0.);
	central = max(central,twisk_warning(record,x,s,w,dx,ds));
	return vec2(central,edge);
}

// Two pavement types. Rigid slabs have sawn joints and a brushed finish.
// A recessed steel drain and its surround sit within the gutter.
vec3 hk_pavement(vec3 road, vec4 record, float x, float s, float barrier, float dx, float ds, float texture_value, float grit) {
	float stone = clamp(.26 + .33*texture_value+.054*grit,.18,.58);
	if ((int(record.r)&8)!=0) {
		float saw = max(hk_line(mod(s+2.45,4.9)-2.45,.011,ds*.54),hk_line(x,.014,dx));
		float grooves = cos(s*87.)*(1.-smoothstep(.012,.083,ds));
		road = mix(road,stone*vec3(1.02,.973,.92),.67);
		road *= 1.0-.43*saw+.017*grooves;
	} else {
		road = mix(road,vec3(.87,.88,.91)*stone,.27);
	}
	float q = abs(x)-barrier;
	float slot = mod(s+(x>0. ? 17. : 8.),27.)-13.5;
	float edge = hk_line(q+.285,.164,dx)*hk_line(slot,.365,ds*.54);
	float grate = .5+.5*cos(slot*79.)*(1.-smoothstep(.02,.084,ds));
	float rim = hk_line(q+.285,.209,dx)*hk_line(slot,.415,ds*.54);
	return mix(road,vec3(.27,.25,.214)*(.35+grate*.5),max(.41*rim,edge));
}
