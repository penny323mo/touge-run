shader_type spatial;
render_mode cull_disabled;
#include "guia_light.gdshaderinc"
#include "horizon.gdshaderinc"
#include "guia_finishes.gdshaderinc"
// UNORM light values, not sRGB. Each connected patch starts and
// ends at texel centres. No mip can blend two unrelated walls.
uniform sampler2D arcade_light : filter_linear, repeat_disable;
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
uniform bool presidente;
uniform bool night;

varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

// A room's back wall is set behind its glass. The visible sliver moves
// with the eye while its lamp and blinds stay in the same bay.
vec3 room_light(vec2 bay, vec3 eye, vec3 outward, float depth) {
	vec2 id = floor(bay);
	vec2 area = fwidth(bay);
	vec3 h = fract(vec3(id.xyx)*vec3(.1031,.1030,.0973));
	h += dot(h,h.yzx + 33.33);
	vec2 occupation = fract((h.xx+h.yz)*h.zy);
	vec2 ray = vec2(dot(eye,vec3(-outward.z,0.,outward.x)),-eye.y);
	vec2 p = fract(bay)-depth*ray/max(.16,abs(dot(eye,outward)));
	vec2 edge = min(p,1.0-p);
	vec2 back = smoothstep(vec2(.015),vec2(.04)+area,edge);
	float shade = smoothstep(.03,.06+area.y,p.y-occupation.x*.49);
	float curtain = smoothstep(.08,.13+area.x,edge.x);
	float lamp = smoothstep(.64,.69,occupation.y);
	float band = .14+.86*back.x*back.y*curtain*shade;
	float blur = smoothstep(.32,.97,max(area.x,area.y));
	return mix(vec3(1.,.59,.31),vec3(.84,.95,1.),step(.75,occupation.x))*mix(lamp*band,.126,blur);
}

// Broad headlamp cones should not bleach a complete vertical wall.
// Feather the correction at the edges of the two storefronts.
float facade_weight(vec2 p, vec2 from, vec2 to) {
	vec2 amount = smoothstep(from,from+vec2(6.),p) * (1.-smoothstep(to-vec2(6.),to,p));
	return amount.x*amount.y;
}

// StarWorld's folded, translucent screen turns the corner at the
// driveway. The light runs through the glass, behind the metal fins.
// The same metre scale continues on both sides of the entrance.
vec3 lantern(vec3 normal) {
	vec2 u = vec2(.99777,.06667);
	vec2 n = vec2(u.y,-u.x);
	vec2 p = wp.xz - vec2(-408.14,-265.19);
	float along = abs(dot(normal.xz,u))>.6 ? 29.-dot(p,n) : dot(p,u);
	vec2 uv = vec2(along,wp.y-12.2);
	float y = clamp(uv.y/14.,0.,1.);
	float flute = cos(uv.x*4.13) * (.5+.5*cos(uv.x*1.19+uv.y*.08));
	float spill = .42 + .25*flute + .15*cos(uv.y*.27) + .13*sin(uv.x*1.61);
	vec3 frost = vec3(.19,.29,.265)+spill*vec3(.049,.095,.14);
	if (!lit) return frost;
	// Embedded groups of frosted starbursts. Integrate their footprint
	// instead of allowing subpixel points to flicker past the car.
	vec2 slot = uv / vec2(5.7,5.2);
	vec2 seed = fract(floor(slot)*mat2(vec2(.37,.73),vec2(.61,.41)));
	vec2 pos = (fract(slot)-.25-.5*seed)*vec2(5.7,5.2);
	vec2 d = abs(pos);
	vec2 q = abs(vec2(pos.x-pos.y,pos.x+pos.y))*.707;
	float px = max(.035,length(fwidth(uv)));
	float star = 1.-smoothstep(.04,.07+px,min(min(d.x,d.y),min(q.x,q.y)));
	star *= (1.-smoothstep(.02,.72+seed.x*.54,length(pos)))*.095/(.095+px);
	vec3 blue = vec3(.039,.192,.652) + spill*vec3(.06,.201,.368);
	blue += star*vec3(.53,.71,.82) + vec3(.054,.077,.093)*(1.-y);
	return mix(frost,blue,night?1.:.57);
}

vec3 bronze_screen(vec3 metal) {
	// Narrow uplights bounce off the copper mesh above each reveal.
	// The lower and upper volumes have different floor rhythms.
	float row = wp.y<55. ? (wp.y-16.71)/5.23857 : (wp.y-56.62)/5.66167;
	float f = fract(row);
	float wash = exp2(-6.*f) + .26*exp2(-10.*(1.-f));
	float value = clamp(.7+metal.g*.57,.72,1.1);
	vec3 sunlit = vec3(.27,.21,.144)*value;
	vec3 light = vec3(.295,.108,.046) + vec3(.78,.29,.056)*wash;
	return lit ? mix(sunlit,light*value,night?1.:.58) : sunlit;
}

// The gold podium is clad in small square panels. Follow the two surveyed
// edges from their common corner. Integrate the joints over the pixel
// footprint so their contrast falls off before they alias at race speed.
vec3 president_finish(vec3 metal, vec3 normal, float edge) {
	vec2 corner = vec2(-471.5754,-301.674);
	vec2 delta = wp.xz-corner;
	vec2 side = abs(normal.xz);
	float col = side.x>side.y ? -delta.y*(48./34.8116) : -delta.x*(63./45.5696);
	vec2 cell = vec2(col,(wp.y-10.25)*(14./10.15));
	vec2 area = max(vec2(.006),fwidth(cell));
	float mask = step(10.247,wp.y)*step(wp.y,20.405)*step(.91,max(side.x,side.y));
	// Keep the cornice and the original edge returns separate from the
	// broad sunlit face. The upper cladding has its own smaller seams.
	if (mask<.5)
		return metal*mix(vec3(1.),vec3(.89,.936,.93),smoothstep(19.,21.,wp.y));
	vec2 c = fract(cell+.5)-.5;
	vec2 joint = 1.-smoothstep(vec2(.005),.018+.66*area,abs(c));
	joint *= min(vec2(1.),.034/area)*(1.-smoothstep(vec2(.28),vec2(.70),area));
	vec2 row = floor(cell);
	float face = fract(dot(fract(row*vec2(.47553,.31717)),vec2(6.88,4.14)))-.5;
	float shade = .79+.21*smoothstep(.0,.74,20.4-wp.y);
	float seam = max(joint.x,joint.y);
	float ripple = face*.048*(1.-smoothstep(.19,.57,max(area.x,area.y)));
	float bevel = dot(joint,clamp(c/area,-1.,1.)*vec2(.15,-.14));
	float rim = .15*edge+.085*smoothstep(11.,20.4,wp.y);
	return metal*vec3(.94,.962,.854)*shade*(.94+rim+ripple-.19*seam+bevel);
}

// Fine joints on the raised ribs and the eight courses behind the name.
// The longer side follows the hotel's angle rather than the world grid.
vec3 tower_inlay(vec3 c, vec3 normal, float edge) {
	vec2 d = wp.xz-vec2(-493.41625,-308.68);
	vec2 face = vec2(dot(d,vec2(.99999139,-.00414957)),dot(d,vec2(.00414957,.99999139)));
	float run = abs(normal.z)>.75 ? face.x : face.y;
	vec2 cell = vec2(run*(22./37.70),(wp.y-68.15)*(8./6.47));
	vec2 area = max(vec2(.004),fwidth(cell));
	vec2 joint = 1.-smoothstep(vec2(.002),.012+.54*area,abs(fract(cell+.5)-.5));
	joint *= min(vec2(1.),.038/area)*(1.-smoothstep(vec2(.22),vec2(.72),area));
	// At the base the rib is a single strip with only horizontal seams.
	joint.x *= step(68.15,wp.y);
	float seam = max(joint.x,joint.y)*(1.-abs(normal.y));
	float shelter = 1.-.22*smoothstep(73.8,74.65,wp.y)*(1.-step(74.7,wp.y));
	return c * vec3(.96,.954,.924)*shelter*(.915+.085*edge-.32*seam);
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
	vec3 normal = mat3(INV_VIEW_MATRIX)*n;
	vec3 eye = mat3(INV_VIEW_MATRIX)*VIEW;
	bool limestone = !landmark && COLOR.a > .782 && COLOR.a <= .805;
	bool lettering = !landmark && ((COLOR.a > .805 && COLOR.a < .835) || (COLOR.a>.545 && COLOR.a<.58));
	bool room = !landmark && COLOR.a >= .835 && COLOR.a < .88;
	bool relief = !landmark && COLOR.a >= .88 && COLOR.a <= .91;
	// Vertex alpha is packed as UNORM8. The untagged housing starts at .77.
	bool gilt = !landmark && abs(COLOR.a-.592)<.006;
	// The older residential ceramic has fine, nearly flush joints.
	// Tag 154 is adjacent to, but distinct from, the forecourt inlays.
	bool ceramic = !landmark && abs(COLOR.a-154./255.)<.0019;
	bool tiled = ceramic || (!landmark && abs(COLOR.a-.612)<.006);
	bool dressed = !landmark && abs(COLOR.a-.632)<.006;
	bool alloy = !landmark && abs(COLOR.a-.652)<.006;
	bool lobby_glass = !landmark && abs(COLOR.a-.672)<.006;
	// Copper-toned glazing on the two sweeps of the lake tower.
	// 174 is a distinct UNORM8 value between the lobby and canopy tags.
	bool lake_glass = !landmark && abs(COLOR.a-174./255.)<.0019;
	bool canopy = !landmark && abs(COLOR.a-.692)<.006;
	bool frost = !landmark && abs(COLOR.a-.712)<.006;
	bool bronze = !landmark && abs(COLOR.a-.732)<.006;
	bool ribbon = !landmark && abs(COLOR.a-.752)<.006;
	vec3 panel = vec3(.0);
	// The cushion mesh has independent radiused normals. The upper
	// folds catch the sky while the recessed seams stay in shadow.
	bool cushion = !landmark && abs(COLOR.a-134./255.)<.0019;
	if (cushion) {
		// The aluminium clamp holds the translucent outer skin against
		// the perimeter of each individual panel.
		float footprint = max(.002,fwidth(UV.x));
		float clamp_band = (1.-smoothstep(.0,.049+.54*footprint,UV.x))*min(1.,.096/footprint);
		float pillow = smoothstep(.018,.56,UV.x);
		float up = smoothstep(-.26,.24,normal.y);
		window = .39+.22*clamp_band;
		vec3 ice = mix(finish,vec3(.76,.843,.903),.26+.28*up);
		float daylight = min(1.,sky_energy)*(.37+.16*up+.15*pillow);
		vec3 haze = mix(vec3(.54,.76,1.),vec3(.92,.94,.97),up*.39+pillow*.31);
		if (lit) {
			// A diffusing strip at the foot of the inner skin washes
			// upwards across each polygon. Its luminous lower edge bends
			// with the asymmetric folds, without a spot at the centre.
			float rake = dot(normal.xz,vec2(.8398,-.5429));
			float depth = smoothstep(.59,.76,finish.g);
			float from_base = .49+.54*UV.y+.42*normal.y+.11*rake;
			float flux = 1.-smoothstep(-.09,.89,from_base);
			float transmission = (.54+.46*smoothstep(.02,.45,UV.x))*(.82+.29*depth);
			float lower = flux*transmission;
			panel = vec3(.023,.061,.161)*(.57+.63*pillow)
				+ vec3(.034,.274,.706)*lower
				+ vec3(.253,.566,.245)*lower*lower;
		} else {
			panel = ice*haze*daylight;
		}
		panel *= 1.-.45*clamp_band;
		finish = mix(ice*.82,vec3(.55,.61,.64),clamp_band);
	} else if (frost) {
		window = .34;
		panel = lantern(normal);
		finish *= .62;
	} else if (bronze) {
		window = .20;
		panel = bronze_screen(finish);
		finish *= .68;
	} else if (ribbon) {
		panel = lit ? vec3(.118,.41,1.21) : vec3(.21,.27,.31);
	} else if (gilt || alloy) {
		// The low brass letters catch the warm light of the porch.
		if (gilt && lit) lights = finish * vec3(1.32,1.20,.96);
		window = .36;
	} else if (lake_glass) {
		// UVs run continuously in measured bays, including the curved
		// returns. Integrate the seals into the glass at long range.
		vec2 area = max(vec2(.002),fwidth(UV));
		vec2 gap = abs(fract(UV+.5)-.5);
		vec2 frame = (1.-smoothstep(vec2(0.),area*.53+.016,gap))*min(vec2(1.),.034/area);
		float edge_seal = max(frame.x,frame.y);
		float lintel = (1.-smoothstep(.034,.15+area.y*.35,gap.y))*(1.-smoothstep(.16,.63,area.y));
		window = .82-.46*edge_seal-.17*lintel;
		finish *= .83-.38*edge_seal-.21*lintel;
		// Warm spill fades on the glass adjacent to the actual light
		// fittings. Stop at the last band where the crown curves up.
		if (lit) {
			float band = (wp.y-16.52)/5.94;
			float offset = abs(band-clamp(floor(band+.5),0.,10.));
			float cove = 1.-smoothstep(.07,.31,offset);
			panel += vec3(.13,.053,.010)*cove*(1.-.88*edge_seal);
		}
	} else if (lobby_glass) {
		window = .84;
		panel = lobby_radiance(wp,normal,eye,lit);
		finish *= .46;
	} else if (limestone || dressed || canopy || tiled) {
		vec3 stone = panel_stone(finish,wp,normal,canopy,dressed,tiled);
		finish = ceramic ? mix(finish,stone,.31) : stone;
	} else if (lettering) {
		lights = finish*2.20;
	} else if (room) {
		// Bespoke glazing uses one UV per bay and storey.
		window = .86;
		if (lit) lights = room_light(UV,eye,normal,.20)*1.18;
	} else if (relief) {
		vec2 cell = vec2(dot(wp.xz,vec2(-normal.z,normal.x)),wp.y)/.98;
		vec2 delta = fract(cell)-.5;
		float sized = 1.-smoothstep(.13,.76,length(fwidth(cell)));
		float cap = 1.-smoothstep(.13,.48,length(delta));
		finish *= 1.+sized*(cap*(delta.y*1.32-delta.x*.37)-.16*smoothstep(.43,.49,max(abs(delta.x),abs(delta.y))));
	} else if (curtain || shop) {
		window = .95;
	} else if (presidente) {
		// The tower is in the same draw as the lobby. Only the tower
		// has tagged glazing, metallic ribs and raised blue letters.
		if (abs(COLOR.a-.63)<.006) {
			finish = tower_inlay(finish,normal,edge);
		} else if (abs(COLOR.a-.86)<.006) {
			window = .58;
			if (lit) lights = room_light(UV,eye,normal,.18)*.74;
		} else if (abs(COLOR.a-.782)<.006) {
			panel = finish*(night?.92:.19);
		} else {
			finish = president_finish(finish,normal,edge);
			window = step(finish.r*1.08,finish.b)*.60;
			if (COLOR.a < .5) lights = finish * 1.4;
		}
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
			// The light part of this 14 by 8 atlas is the concrete
			// spandrel. It must not glow at night or mirror the sky.
			face = texture(housing,uv).rgb;
			float clear = 1.-smoothstep(.19,.44,face.g);
			if (lit) lights = clear*room_light(uv*vec2(14.,8.),eye,normal,.37)*.66;
			face *= mix(vec3(.85,.82,.77),vec3(.70,.95,1.09),clear);
		}
		window = tower ? clamp(.45 + 1.5*(face.b-face.r),.02,.92) : .81*(1.-smoothstep(.16,.39,face.g));
		finish = face * (.56 + finish*.72);
		finish *= .79+.21*smoothstep(.0, .32, UV.y);
	}
	float cover, height;
	vec3 lamps;
	vec3 irradiance = city_irradiance(wp,normal,cover,height,lamps);
	float soffit = 1.0-smoothstep(-.9,-.12,normal.y);
	float facing = smoothstep(-.05,.75,dot(normal,to_sun));
	float top = smoothstep(0.,28.,height);
	vec3 wall = finish * (1.0-.30*soffit);
	// A single roof height cannot describe a street under an inhabited
	// building. The chart uses actual geometry for contact and daylight.
	bool charted = !landmark && UV2.x>.0001;
	float ambient = 1.;
	float sunlit = 1.;
	float fixture = 0.;
	if (charted) {
		vec4 visibility = textureLod(arcade_light,UV2,0.);
		ambient = visibility.r;
		// At night the second component contains the light received from
		// actual, unoccluded ceiling fixtures. There is no directional sun.
		fixture = night ? visibility.g : 0.;
		float beam = night ? 0. : dot(visibility.gba,sun_channel);
		float direct = dot(sun_channel,vec3(1.));
		sunlit = 1. - direct + beam;
		// A clouded sky has no directional footprint. Shaded walls retain
		// a cooler sky component, recessed corners receive less bounce.
		float open_air = .38+.62*smoothstep(.025,.94,ambient);
		vec3 diffuse = mix(vec3(.48,.565,.68),vec3(.99),sunlit);
		float angle = smoothstep(.0,.52,dot(normal,to_sun));
		diffuse = mix(vec3(.89),diffuse,.42+.58*angle);
		irradiance = mix(irradiance,diffuse*open_air,night?.45:.91);
		cover = mix(cover,1.-sunlit,direct);
	}
	// Daylight on the upper surface of a tiled drive depends on the
	// part of the sky seen by the pavement, not a deck above it.
	float shelter = charted && tiled ? (1.-sunlit)*(1.-.47*ambient) : 0.;
	ALBEDO = wall * irradiance * (1.-.56*shelter);
	// The shared wide headlamp illuminates upper floors at a grazing
	// angle. Taper its response above street level on vertical walls.
	// Limit the hotel forecourt response to its block. A smooth
	// transition on the approaches keeps the next corner and the
	// hill-side walls on their normal lighting model.
	float frontage = 0.0;
	if (night && !landmark) {
		vec2 inward = smoothstep(vec2(66.,-526.),vec2(176.,-442.),wp.xz);
		vec2 outward = 1.-smoothstep(vec2(339.,-260.),vec2(420.,-201.),wp.xz);
		frontage = inward.x*inward.y*outward.x*outward.y;
		// The twin towers of Casa Silva Mendes and Hotel Guia face the
		// headlamps directly over the brow. Keep the falloff inside
		// this block, clear of the hairpin, hillside and school.
		vec2 entry = smoothstep(vec2(-138.,-860.),vec2(-114.,-837.),wp.xz);
		vec2 exit_edge = 1.0-smoothstep(vec2(-54.,-791.),vec2(-35.,-772.),wp.xz);
		frontage = max(frontage,entry.x*entry.y*exit_edge.x*exit_edge.y);
		float star = facade_weight(wp.xz,vec2(-451.,-297.),vec2(-361.,-215.));
		float lisboa = facade_weight(wp.xz,vec2(-743.,-369.),vec2(-657.,-290.));
		// Both sides of the real service lanes, including the terraces
		// opposite the station, receive sidelights at a grazing angle.
		float judiciary = facade_weight(wp.xz,vec2(-143.,-389.),vec2(129.,-210.));
		frontage = max(max(frontage,judiciary),max(star,lisboa));
		// The service lane exposes the end wall of Seng Vo head-on.
		// Keep the falloff within the block, away from both pavements.
		float seng_vo = facade_weight(wp.xz,vec2(-465.,-324.),vec2(-418.,-297.));
		frontage = max(frontage,seng_vo);
		// Only the recessed Oceanus colonnade is behind this return.
		// Keep the road, bridge trusses and hotel beyond it unaffected.
		vec2 origin = wp.xz-vec2(677.78,-645.93);
		vec2 local = vec2(dot(origin,vec2(-.8398,.5429)),dot(origin,vec2(-.5429,-.8398)));
		vec2 arcade = smoothstep(vec2(-.65),vec2(.83),local)*
			(1.-smoothstep(vec2(88.6,75.3),vec2(89.2,76.5),local));
		float ceiling = 1.-smoothstep(8.65,9.43,wp.y);
		frontage = max(frontage,arcade.x*arcade.y*ceiling);
		float spill = mix(.73,.866,smoothstep(.23,3.75,height));
		ALBEDO *= 1.0-(1.0-abs(normal.y))*spill*frontage;
	}
	ROUGHNESS = alloy ? .29 : (.8-.52*window);
	if (dressed || tiled) ROUGHNESS = .51+.22*shelter;
	SPECULAR = .23+.31*window;
	EMISSION = panel + wall * ((night ? .035 : .104)*irradiance + lamps*.74);
	if (presidente) {
		// Keep the dark lobby and the relief of the metal cornice. The
		// player spotlight is shared by the road and the whole vehicle.
		// Only reduce how much of its high-angle spill this building returns.
		float podium = smoothstep(9.97,10.26,wp.y)*(1.-smoothstep(20.38,20.57,wp.y));
		float upright = 1.-abs(normal.y);
		float panel_band = podium*upright;
		ROUGHNESS = mix(ROUGHNESS,.58,panel_band);
		if (night) {
			float upper = smoothstep(4.2,10.25,wp.y);
			float shield = (.47+.31*upper)*(.58+.42*upright);
			ALBEDO *= 1.-shield;
			SPECULAR *= 1.-.81*upper;
			float corner = .84+.16*smoothstep(-.15,.8,normal.z);
			float bounce = .44+.56*(1.-smoothstep(10.25,20.4,wp.y));
			EMISSION += wall*vec3(.65,.534,.405)*corner*(.36+.64*bounce)*(.62+.38*panel_band);
		}
	}
	// Cool sky scattered back from the opposite block, strongest
	// under an overhang. Glazing already reflects the opposite side.
	if (!night) {
		EMISSION += wall*vec3(.088,.096,.109)*(.5+.5*cover)*(1.-.52*window)*(1.-soffit)*min(1.,sky_energy);
	}
	if (!landmark && (canopy || dressed || tiled || soffit>.45)) {
		// Daylight from the apron reaches the ceiling even under deep
		// arcades. Warm fixtures take over at night. Dark recesses behind
		// the facade remain distinct from outward-facing piers.
		vec3 bounce = night ? vec3(.258,.196,.146) : vec3(.33,.334,.355)*min(1.,sky_energy);
		float floor_return = clamp(.19+.81*soffit+.13*cover,0.,1.);
		if (canopy || tiled) floor_return = (.17+.43*ambient)+.33*soffit;
		EMISSION += finish*bounce*floor_return*(1.-.66*shelter);
	}
	if (charted && !night) {
		EMISSION *= mix(.58+ambient*.42,1.,max(sunlit,window));
	}
	if (lit) EMISSION += lights * (night ? .66 : .29);
	// Diffuse courtyard bounce under the covered hotel face. Preserve
	// the dark soffits, and let the street lamps take over at night.
	if (night && !landmark) {
		vec3 evening = mix(vec3(.115,.072,.027),vec3(.041,.068,.135),smoothstep(4.,12.,height));
		EMISSION += wall*evening*(1.-soffit)*frontage;
		if (dressed || canopy || tiled) {
			float bounce = .045 + ambient*(.018+.093*soffit);
			EMISSION += finish*vec3(1.,.87,.72)*bounce;
		}
		EMISSION += finish*vec3(.435,.381,.316)*fixture*(.73+.27*ambient);
	}
	if (!night && (limestone || relief || lettering)) {
		vec3 sandy = vec3(.32,.225,.128);
		EMISSION += wall*sandy*(.7+.30*cover)*(1.-soffit)*min(1.,sky_energy);
	}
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
		if (lake_glass) {
			// The tea-coloured film transmits the sky near the tangent,
			// and the warm slope of the cornice remains a separate mesh.
			vec3 copper = mix(vec3(.93,.54,.32),vec3(.78,.69,.62),edge);
			colour = colour*copper;
			float horizon = 1.-smoothstep(.0,.32,abs(reflected.y-.055));
			EMISSION += colour*(.28+.21*horizon)*window*(night?.34:1.);
		} else if (shop) {
			float interior = smoothstep(2.85,3.6,wp.y)*(1.-smoothstep(5.32,5.78,wp.y));
			float street_band = 1.0-smoothstep(.05,.25,abs(reflected.y-.06));
			float lobby = .70+.30*sin(wp.x*.85+wp.z*1.42);
			EMISSION += vec3(.86,.488,.179)*interior*lobby*(lit?.69:.14);
			EMISSION += vec3(.15,.21,.26)*street_band*sky_energy;
		} else if (alloy || gilt) {
			float h = smoothstep(-.14,.13,reflected.y);
			float cityline = (.12+.21*h+.23*edge)*(night?.38:1.);
			EMISSION += colour*cityline+finish*vec3(.18,.16,.12)*(.6+.4*h);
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
