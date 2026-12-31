shader_type spatial;
render_mode cull_disabled;
// Material numbers and UV basis in tools/shuto/road/structure.py.
// Survey chainage is fixed even when the player runs in reverse.
#include "tunnel_light.gdshaderinc"
#include "road_shadow.gdshaderinc"
uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D road_shade : filter_linear_mipmap, repeat_disable;
uniform bool night;
uniform bool wet;
uniform bool lit;
uniform float twilight;
uniform vec3 to_sun;
uniform vec2 tubes[6];
varying vec2 enclosure;

void vertex() {
	// Deck rails run round the whole circuit. Compute portal distance
	// at their 2 m samples in survey space, before rasterisation.
	enclosure = vec2(0.);
	if (COLOR.a*255. < 1.5) {
		for (int i=0;i<6;i++) {
			float d = min(UV.x-tubes[i].x,tubes[i].y-UV.x);
			if (d > -4.) {
				enclosure = vec2(smoothstep(-.4,5.6,d),UV.x-tubes[i].x);
			}
		}
	}
}

float seam(float x, float pitch, float radius, float footprint) {
	float dx = max(.001,footprint);
	float d = abs(mod(x+.5*pitch,pitch)-.5*pitch);
	return (1.-smoothstep(max(0.,radius-dx),radius+dx,d))*min(1.,radius/dx);
}

void fragment() {
	float s = UV.x;
	float h = UV.y;
	float dx = clamp(.58*fwidth(s),.001,1.5);
	float dy = clamp(.58*fwidth(h),.001,1.5);
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	int tag = int(round(COLOR.a*255.));
	vec3 tint = COLOR.rgb;
	vec3 glow = vec3(0.);
	float grain = texture(aggregate,vec2(s*.39,h*.47)).g;
	float streak = texture(noise_map,vec2(s*.089,h*.075)).r;
	float rain = texture(noise_map,vec2(s*1.09,h*.087)).r;
	float cover = 0.;
	if (tag<=5 && shade_layout.x>0.) {
		vec2 loc = road_shadow_uv(s,0.);
		cover = textureLod(road_shade,loc,clamp(log2(1.+dx*9.),0.,2.)).r;
	}
	float metal = .0;
	float rough = wet ? .55 : .82;
	float spec = .34;
	if (tag==0 || tag==1 || tag==2 || tag==5) {
		// Cast concrete. The toe collects tyre dirt and washed-out aggregate.
		float joins = seam(s,4.,.012,dx);
		float edge = tag==1 ? .98 : smoothstep(.02,.30,h);
		float patina = .81+.28*grain+.109*streak;
		float drip = smoothstep(.54,.78,rain)*smoothstep(.22,.89,h);
		tint *= (patina-.13*drip)*(1.-.52*joins)*(.58+.42*edge);
		if (tag==0) {
			float bolt = seam(s-.86,2.,.026,dx)*seam(h-.31,.387,.024,dy);
			float mark = seam(s-1.45,16.,.096,dx)*seam(h-.765,4.,.038,dy);
			tint *= 1.-bolt*.63;
			tint = mix(tint,vec3(.985,.655,.099),mark);
			glow += vec3(.57,.226,.02)*mark*(lit?.61:.13);
		}
		if (tag==2) {
			float stiff = seam(s,3.,.069,dx);
			float web = 1.-smoothstep(-.12,-.09,h);
			tint = mix(tint,vec3(.26,.339,.392)*(.58+.32*grain+.34*stiff),web);
		}
		if (tag==5) {
			float lift = seam(h,.59,.012,dy);
			tint *= (.59+.41*smoothstep(.6,4.7,h))*(1.-.26*lift);
			tint *= mix(vec3(1.),vec3(.71,.76,.62),smoothstep(.5,.75,streak)*.54);
		}
	} else if (tag==3) {
		// Zinc posts, perforated acoustic panels and their pressed top rail.
		float rib = seam(s,2.,.057,dx);
		float bar = seam(h-.94,.493,.022,dy);
		float flutes = seam(h,.061,.016,dy);
		float light_edge = seam(s+.068,2.,.017,dx);
		tint *= (.99-.13*flutes-.115*rain-.33*bar)*(1.-.067*seam(s-.027,2.,.132,dx));
		tint *= (.69+.31*smoothstep(.92,1.61,h));
		tint = mix(tint,vec3(.286,.333,.353),rib)+vec3(light_edge*.205);
		metal=.29;
		rough=wet?.28:.55;
	} else if (tag==4) {
		tint *= .68+.255*seam(h,.85,.083,dy)+.11*grain;
	} else if (tag==10) {
		tint *= .51+.28*grain+.13*rain;
	} else {
		// Light bays register to the same chainage as the car's reflection.
		float pool = tube_spill(s);
		float lamp = seam(s-2.,12.,.71,dx);
		float local = (1.-smoothstep(.01,3.42,abs(h-4.78)))*pool;
		tint *= .42;
		if (tag==6) {
			float tile = max(seam(s,.45,.005,dx),seam(h,.219,.004,dy));
			float band = smoothstep(1.70,1.73,h)*(1.-smoothstep(1.83,1.87,h));
			float lower = smoothstep(1.18,1.45,h);
			float dirt = (1.-lower)*.21+.105*rain+.13*seam(h-2.69,5.,.047,dy);
			float bay = seam(s-60.,96.,1.,dx);
			float return_glow = seam(s-60.,96.,5.8,dx)*seam(h-3.5,6.,1.56,dy);
			tint *= (1.-.23*tile)*(1.-.27*seam(s,6.,.035,dx))*(.95+.19*grain-dirt);
			tint *= mix(vec3(1.),vec3(.61,.685,.654),band);
			glow += tint*vec3(.6,.68,.73)*(.49+pool*.71);
			glow += vec3(.009,.224,.157)*return_glow*(.24+bay*.57);
			glow += tint*vec3(.93,.946,.83)*local*.92;
			tint *= .19;
			rough=.57;
		} else if (tag==7) {
			// h runs across the soffit. Transverse construction joints
			// and cable trays catch spill from the two banks of lights.
			float panel = seam(s,6.,.047,dx);
			float tray = seam(abs(h)-2.38,8.,.163,dy);
			float bracket = seam(s,3.,.048,dx)*tray;
			float edge = smoothstep(.54,3.49,abs(h));
			float stain = .952+.079*streak+.102*grain-.025*rain;
			float vault = (.161+.049*edge)*(.81+.39*pool)*stain;
			vault = mix(vault*(1.-.46*panel),.04+.075*pool,tray)+.106*bracket;
			glow = vec3(.916,.961,1.)*vault;
			tint *= .17;
			rough=.88;
		} else if (tag==8) {
			tint *= .095;
			float lens = (1.-smoothstep(.093,.157,abs(h-.165)))*lamp;
			glow = vec3(.069,.08,.098)+vec3(.935,.975,1.)*lens*1.74;
		} else if (tag==12) {
			float plate = seam(s,2.,.018,dx);
			float conduit = seam(h-.048,.098,.012,dy);
			float clip = seam(s-1.,2.,.052,dx);
			float upper = smoothstep(.201,.219,h);
			vec3 trunk = mix(vec3(.043,.054,.061),vec3(.163,.22,.241),upper);
			trunk *= (.7+.43*pool)*(.83+grain*.22-.42*conduit-.34*plate);
			glow = trunk+vec3(.103,.122,.134)*clip*(.38+pool);
			tint *= .20;
			metal=.42;
			rough=.48;
		} else if (tag==11) {
			float jamb = step(.054,s)*step(s,.151)*step(.24,h)*step(h,.92);
			float bar = step(.77,h)*step(h,.91)*step(.26,s)*step(s,.86);
			float pane = step(.51,h)*step(h,.74)*step(.30,s)*step(s,.81);
			tint *= 1.-.58*pane;
			float symbol = seam(h-.32,.14,.014,dy);
			glow = vec3(.067,.11,.098)+vec3(.047,.73,.459)*(jamb+bar);
			glow += vec3(.88,.975,1.)*(bar*seam(s-.31,.14,.023,dx)+jamb*symbol);
			// High green locator with a bright door, step and handle.
			if (h>1.) {
				float box = min(min(s,1.-s),min(h-1.,2.-h));
				float edge = smoothstep(.028,.071,box);
				vec2 sign_uv = vec2(s,h-1.);
				vec2 frame = step(abs(sign_uv-vec2(.5,.5)),vec2(.221,.292));
				vec2 void_uv = step(abs(sign_uv-vec2(.491,.474)),vec2(.138,.252));
				float glyph = max(frame.x*frame.y-void_uv.x*void_uv.y,0.);
				glow = (vec3(.023,1.022,.50)+vec3(1.42,.88,1.)*glyph)*edge;
				tint*=.15;
			}
		} else {
			tint *= .69+.32*grain;
			glow = vec3(.123,.133,.146)*(.63+.63*pool)+tint*lamp*.53;
		}
		spec=.16;
	}
	if (tag<=5) {
		tint *= 1.-.48*cover;
		// Remove the white clip at the top of sunlit metal screens.
		float direct = max(dot(n,to_sun),0.)*(night?0.:1.);
		tint *= 1.-(.19+.09*direct)*(1.-cover);
		float fill = .84-.69*max(dot(n,to_sun),.0);
		glow += tint*mix(vec3(.104,.134,.185),vec3(.211,.144,.118),twilight)*fill*(night?.16:1.);
		if (wet) tint *= .914;
		if (enclosure.x>0.) {
			// The continuous divider must not keep a sunlit side in a bore.
			// Illumination follows the same 12 m fittings as the walls.
			float pool = tube_spill(enclosure.y);
			float occlusion = tag==1 ? 1.15 : .52+.30*smoothstep(-.12,.89,h);
			float guide = tag==0 ? seam(s-1.45,16.,.096,dx)*seam(h-.765,4.,.038,dy) : 0.;
			float line = seam(s,4.,.016,dx);
			vec3 base = vec3(.277,.311,.318)*occlusion*(.47+.51*pool);
			base *= (.834+.24*grain-.31*line-.108*rain);
			glow = mix(glow,base+vec3(.73,.38,.075)*guide,enclosure.x);
			tint *= 1.-.941*enclosure.x;
			spec *= 1.-.85*enclosure.x;
		}
	}
	ALBEDO=tint;
	EMISSION=glow;
	METALLIC=metal;
	ROUGHNESS=rough;
	SPECULAR=spec;
}
