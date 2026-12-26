shader_type spatial;
#include "street_beam.gdshaderinc"
#include "street_profile.gdshaderinc"
#include "shop_light.gdshaderinc"
#include "horizon.gdshaderinc"
uniform sampler2D deck : source_color, filter_linear_mipmap, repeat_enable;
uniform float sky_energy = 1.0;
uniform sampler2D street_light : filter_linear, repeat_disable;
uniform int street_sun = 0;
uniform bool baked_sun = false;
// Instanced arcade, balcony, bay, tower and roof assemblies. UV2 contains
// the finish index and the local ambient occlusion of the authored surface.
// Per-lot RGB varies the finish, paint and occupied rooms.
uniform sampler2D wall_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // concrete tiles
uniform sampler2D wall_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // facade tiles
uniform sampler2D wall_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // brick
// Photographed curtain-wall facades (ambientCG, CC0) for the towers: real mullions, spandrels and
// lit offices instead of the drawn grid. One tile = 8 storeys.
uniform sampler2D tower_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tower_a_em : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tower_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tower_b_em : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tower_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float photo = 0.0;          // 1 when the tower textures are set
uniform float lit_ratio = 0.36;
uniform float twilight = 0.0;
uniform vec3 to_sun;
uniform bool night = false;
varying vec3 wp;
varying vec3 wn;
varying float height_m;
varying float width_m;
varying float rise;

void vertex() {
	// A shopfront always meets its first slab at 4.5 m over the street,
	// even when the storeys above use very different floor heights.
	height_m = length(MODEL_MATRIX[1].xyz);
	width_m = 0.5 * (length(MODEL_MATRIX[0].xyz) + length(MODEL_MATRIX[2].xyz));
	float h = VERTEX.y + 0.5;
	if (height_m >= 8.0 && height_m < 21.5) {
		float cornice = 5.1 / height_m;
		h = min(h / 0.30, 1.0) * cornice + max(0.0, h - 0.30) * (1.0 - cornice) / 0.70;
		VERTEX.y = h - 0.5;
	}
	rise = h * height_m;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
float hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031,.1030,.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}
float opening(vec2 p, vec2 radius, vec2 aa) {
	vec2 mask = 1.0 - smoothstep(radius-aa, radius+aa, abs(p));
	return mask.x*mask.y;
}
void fragment() {
	// Surface code and self-occlusion come from the modelling tool. Each
	// balcony soffit, rail, column and window has its own normal and depth.
	float face = round(UV2.x);
	float ao = UV2.y;
	vec3 n = normalize(wn);
	vec3 eye = CAMERA_POSITION_WORLD - wp;
	float dist = length(eye);
	vec3 ray = normalize(eye);
	vec3 reflection = reflect(-ray,n);
	float rim = 1.0 - abs(dot(ray,n));
	float high = smoothstep(2.5,28.0,wp.y);
	float key = max(0.0, dot(n,to_sun));
	float side = max(0.0, dot(reflection,to_sun));
	float band = 1.0 / (1.0 + 18.0*(1.0-side));
	vec3 sky = vec3(0.0);
	if (face <= 2.0 || face == 8.0 || face == 9.0) {
		vec3 deck_rgb = textureLod(deck,sky_uv(reflection,to_sun),2.0).rgb;
		vec3 air = sky_radiance(deck_rgb, reflection, to_sun, twilight) * sky_energy;
		// From the ground a window reflects the street opposite. At
		// grazing angles the reflected ray clears the opposite roof.
		float open_air = smoothstep(-.025,.26,reflection.y+.081*high);
		vec3 opposite = mix(vec3(.15,.19,.235),vec3(.292,.21,.16),twilight);
		if(night) opposite = vec3(.082,.119,.195);
		sky=mix(opposite,air,open_air) + (night ? vec3(0.) : vec3(.16,.12,.071)*band*open_air);
	}
	float day = night ? 0.0 : 1.0;
	vec2 wallcoord = vec2(dot(wp.xz,vec2(n.z,-n.x)),wp.y)*.205;
	float hue = COLOR.g;
	vec3 stucco = mix(vec3(.67,.65,.55),vec3(.94,.82,.58),COLOR.r);
	if(hue < .32) stucco = mix(vec3(.40,.53,.56),vec3(.57,.69,.65),COLOR.b);
	else if(hue < .54) stucco = mix(vec3(.65,.39,.32),vec3(.93,.67,.51),COLOR.r);
	vec3 stone = texture(wall_a,wallcoord).rgb;
	float grain = clamp(.7 + stone.g*.73,.73,1.15);
	vec3 mat = stucco*grain;
	vec3 glow = vec3(0.0);
	float glass = 0.0;
	float metal = 0.0;
	if(face==0.0) {
		// A return wall can be as close as the actual shop window. Give it
		// a plinth, individual bays, deep pilasters and an occupied lobby.
		vec2 uv=vec2(UV.x,wp.y/5.1);
		vec2 cell=fract(uv)-.5;
		vec2 aa=clamp(fwidth(uv)*.56,vec2(.001),vec2(.27));
		float pick=hash(floor(uv)+COLOR.rb*33.0);
		float u=dot(ray.xz,vec2(n.z,-n.x));
		vec2 projected=vec2(uv.x,wp.y*.24)-vec2(u,ray.y)*.48/(.28+abs(dot(n,ray)));
		vec2 beyond=fract(projected)-.5;
		float entrance=opening(cell+vec2(0.0,.092),vec2(.426,.322),aa);
		float pier=1.0-smoothstep(.039-aa.x,.062+aa.x,abs(abs(cell.x)-.443));
		float head=1.0-smoothstep(.012-aa.y,.026+aa.y,abs(cell.y-.305));
		float lobby=opening(beyond,vec2(.353,.328),aa);
		float fin=1.0-smoothstep(.006-aa.x,.023+aa.x,abs(abs(cell.x)-.139));
		float bar=1.0-smoothstep(.008-aa.y,.027+aa.y,abs(cell.y-.097));
		float detail=1.0-smoothstep(27.0,74.0,dist);
		glass=entrance*(1.0-max(fin,bar)*detail);
		vec3 facing=texture(wall_b,wallcoord*.879).rgb;
		vec3 plinth=mix(vec3(.182,.163,.138),stucco,.44)*(.43+.71*grain);
		mat=mix(facing*.83,plinth,clamp(.26+pier*.69+head*.61,0.0,1.0));
		mat*=.73+.27*smoothstep(-.5,-.27,cell.y);
		float illum=step(.375,pick);
		vec3 room=mix(vec3(.21,.34,.49),vec3(.91,.603,.344),illum);
		// A separate plane behind the mullions. Two downlights wash
		// the back wall. Ribs stop below the clerestory.
		float alcove=1.0-smoothstep(.0,.23,abs(abs(beyond.x)-.19));
		float wash=alcove*smoothstep(-.35,.28,beyond.y);
		float ribs=opening(vec2(fract(projected.x*5.)-.5,beyond.y+.073),vec2(.064,.259),aa*vec2(5.,1.));
		float counter=opening(vec2(beyond.x,beyond.y+.22),vec2(.254,.073),aa);
		float ceiling=opening(beyond-vec2(0,.222),vec2(.293,.022),aa);
		vec3 back=room*(.17+.42*lobby+.34*wash)*(1.0-.42*ribs*detail-.64*counter);
		back*=mix(.29,1.0,smoothstep(.14,.39,pick));
		mat=mix(mat,vec3(.054,.083,.107),glass);
		glow=(back*(.51+.62*lit_ratio)+room*ceiling*detail*.86+sky*(.19+.35*rim*rim))*glass;
	} else if(face<=2.0 || face==8.0) {
		vec2 f=fract(UV);
		vec2 aa=clamp(fwidth(UV)*.52,vec2(.002),vec2(.24));
		vec2 address=floor(UV)+COLOR.rb*61.0;
		float seed=hash(address);
		float lit=step(1.0-lit_ratio,seed);
		vec3 warm=mix(vec3(1.0,.72,.38),vec3(.62,.83,1.0),step(.68,fract(seed*41.0)));
		vec2 opening_size = face==8.0 ? vec2(.487,.346) : vec2(.35,.384);
		vec2 offset = f-vec2(.5,.5);
		float sill = opening(offset,opening_size+vec2(.043,.038),aa);
		float aperture = opening(offset,opening_size,aa);
		float mullion=1.0-smoothstep(.007-aa.x,.022+aa.x,abs(offset.x));
		float header=1.0-smoothstep(.008-aa.y,.023+aa.y,abs(offset.y-.188));
		float frame=max(mullion,header);
		glass=aperture*(1.0-frame);
		vec2 inside=f+vec2(dot(ray.xz,vec2(n.z,-n.x)),-ray.y)*.19;
		float rear=opening(inside-.5,vec2(.34,.345),aa);
		float shade=smoothstep(.66,.94,inside.y);
		float fittings=1.0-.48*step(.74,fract(seed*9.0))*smoothstep(.4,.71,f.y);
		float room=(.21+.32*rear+.34*shade)*fittings;
		if(face==1.0) mat=texture(wall_c,wallcoord*1.33).rgb*1.03;
		if(face==8.0) mat=vec3(.19,.26,.29)*grain;
		// Short contact gradients stay local to the lintel. The floor above
		// really occludes the bay when passing below it.
		mat *= (.66+.34*smoothstep(.03,.32,1.0-f.y))*(.84+.16*COLOR.b);
		mat=mix(mat,vec3(.095,.091,.082),sill);
		mat=mix(mat,vec3(.062,.092,.115)*(.64+room),glass);
		glow=(sky*(.15+.27*rim*rim+.103*high)+warm*lit*room*(.94-day*.59))*glass;
	} else if(face==9.0) {
		vec2 coord=vec2(UV.x*width_m,rise)/27.0 + COLOR.rb*5.0;
		float pick=fract(COLOR.r*3.7+COLOR.b*1.3);
		if (pick<.4) {
			mat=texture(tower_a,coord).rgb;
			glow=texture(tower_a_em,coord).rgb;
		} else if (pick<.75) {
			mat=texture(tower_b,coord).rgb;
			glow=texture(tower_b_em,coord).rgb;
		} else {
			mat=texture(tower_c,coord).rgb;
		}
		mat=mix(stucco*grain,mat*(.63+.38*COLOR.b),photo);
		float pane=smoothstep(.055,.23,mat.b);
		glass=.34+.5*pane;
		// The photographic atlas repeats. Dim groups of offices across
		// neighbouring floors using fixed world height and lot colour.
		float occupied = hash(vec2(floor(rise/3.375),floor(COLOR.r*177.)));
		glow *= lit_ratio * (.48 + .59*smoothstep(.25,.8,occupied));
		glow += sky*glass*(.08+.25*high+.15*rim*rim);
	} else if(face==3.0) {
		mat=vec3(.875,.824,.68)*grain;
	} else if(face==4.0) {
		mat=stone*1.17;
	} else if(face==5.0) {
		mat=vec3(.13,.25,.24)*grain;
		metal=.42;
	} else if(face==6.0 || face==15.0) {
		mat=(face==6.0?vec3(.063,.085,.101):vec3(.30,.34,.37))*grain;
		metal=.54;
	} else if(face==10.0) {
		mat=vec3(.19,.19,.188)*grain;
	} else if(face==11.0 || face==13.0) {
		float vent=fract((face==11.0?wp.y:UV.x*width_m*.36)*4.0);
		float slat=mix(.4+.6*smoothstep(.27,.47,vent),.72,smoothstep(30.0,90.0,dist));
		mat=(face==11.0?vec3(.29,.318,.33):vec3(.14,.235,.225))*slat;
		metal=.27;
	} else if(face==12.0) {
		mat=mix(vec3(.062,.219,.22),vec3(.55,.26,.105),step(.44,hue))*grain;
	} else if(face==14.0) {
		mat=vec3(.52,.218,.135)*(.73+.21*grain+.09*cos(UV.x*186.0));
	} else if(face==16.0) {
		mat=vec3(.29,.30,.31);
		glow=vec3(.99,.78,.49)*lit_ratio*.82;
	}
	// The ground floors receive less open sky. Warm sun reaches the tops,
	// cool bounce separates the undersides from the dark interiors.
	float under=1.0-smoothstep(1.0,11.0,wp.y);
	float cavity=ao*(1.0-.17*under);
	vec3 tint = mix(vec3(.81,.89,1.0),vec3(1.07,1.0,.925),key);
	vec3 fill = mix(vec3(.079,.097,.128),vec3(.141,.101,.079),twilight);
	if(night) fill = vec3(.114,.153,.227);
	// Less sky reaches the base of a building facing another block.
	// At distance, preserve the upper storeys as separate silhouettes.
	if (street_uv.z > 0.0) {
		vec2 outward = wp.xz + n.xz * 3.2;
		vec4 terrain = texture(street_light, parcel_uv(outward));
		float shelter = street_sun == 1 ? terrain.g : (street_sun == 2 ? terrain.b : terrain.a);
		float foot = 1.0 - smoothstep(.05,2.7,wp.y);
		float self = 1.0 - smoothstep(-.15,1.05,wp.y);
		float shade = baked_sun && street_sun > 0 ? shelter * (1.0-smoothstep(1.0,21.0,wp.y)) : 0.0;
		cavity *= (1.0 - .33*foot - .31*self) * (1.0-.39*shade);
		glow *= (1.0-.37*shade*day)*(1.0-.3*self);
		if (lamp_return.r > 0.0 && wp.y < 8.1) {
			glow += lamp_wash(parcel_uv(wp.xz),wp.y) * mat * (.84-.48*glass);
		}
	}
	ALBEDO=mat*tint*cavity;
	ROUGHNESS=mix(.87,.22,glass)-metal*.33;
	METALLIC=.15*glass+metal;
	SPECULAR=.34;
	EMISSION=(glow+fill*mat*(.87-.42*max(n.y,0.0))*(.46+day*.54))*ao;
}
