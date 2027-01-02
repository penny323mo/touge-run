shader_type spatial;
render_mode cull_disabled;
#include "guia_light.gdshaderinc"
#include "horizon.gdshaderinc"
#include "salisbury.gdshaderinc"
uniform sampler2D carriageway : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 asphalt_tint = vec3(1.);
uniform sampler2D aggregate : filter_linear_mipmap, repeat_enable;
uniform sampler2D crags : filter_linear_mipmap, repeat_enable;
uniform sampler2D deck : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D glass_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glass_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D housing : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lights_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D lights_b : filter_linear_mipmap, repeat_enable;
uniform bool urban;
uniform bool lit;
uniform bool wet;
uniform bool night;
uniform float twilight;
uniform float sky_energy;
uniform vec3 to_sun;
varying vec3 wp;

void vertex() { wp = VERTEX; }

// Low-contrast seams at one physical scale, irrespective of facade UV seams.
// Resolve to the mean colour in a very oblique or distant view.
float joint(vec2 grid, vec2 footprint) {
	vec2 width = max(vec2(.001),footprint);
	vec2 d = abs(fract(grid+.5)-.5);
	vec2 lines = (1.-smoothstep(vec2(.006),vec2(.013)+.61*width,d))*.025/(width+.025);
	return max(lines.x,lines.y);
}

#include "survey_beam.gdshaderinc"
#include "twisk_buildings.gdshaderinc"

void fragment() {
	vec3 view = mat3(INV_VIEW_MATRIX)*VIEW;
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	if (dot(n,view)<0.) {
		n = -n;
		NORMAL = -NORMAL;
	}
	vec3 reflected = reflect(-view,n);
	float fresnel = pow(1.-clamp(dot(n,view),0.,1.),3.);
	vec2 area = max(vec2(.001),fwidth(UV));
	float grain = texture(aggregate,UV*.274).r;
	vec2 stone_uv = UV*vec2(.074,.119);
	vec2 fall_uv = UV*vec2(.38,.063);
	vec2 stone_x = dFdx(stone_uv), stone_y = dFdy(stone_uv);
	vec2 fall_x = dFdx(fall_uv), fall_y = dFdy(fall_uv);
	vec3 finish = COLOR.rgb;
	int code = int(round(COLOR.a*255.));
	float cover=0.;
	float height=0.;
	vec3 lamps = vec3(0.);
	vec3 energy = vec3(1.);
	if (city_uv.z>0.) energy = city_irradiance(wp,n,cover,height,lamps);
	float chamber = 0.;
	float window = 0.;
	float metal = 0.;
	float hard = 0.;
	vec3 glow = vec3(0.);
	float powered = lit ? (night ? 1. : .55) : 0.;
	vec2 uv = UV/vec2(15.,12.);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float distant = smoothstep(49.,225.,-VERTEX.z);
	bool district = !urban && code>=22 && code<=32;
	if (district && code==29) {
		village_glass(UV,area,view,n,powered,finish,window,glow);
	} else if (district && code>=28) {
		float streak = 0.;
		if (code==28 || code==31)
			streak = textureGrad(crags,fall_uv,fall_x,fall_y).g;
		village_finish(code,UV,area,grain,streak,finish,metal);
	} else if (district) {
		tower_finish(code,UV,area,powered,finish,window,glow);
	} else if (code>=6 && code<=8) {
		if (urban) {
			// Blend the tight mullions into the reflected sky in the distance.
			dx *= 1.+1.25*distant;
			dy *= 1.+1.25*distant;
			vec3 facade;
			if (code==6) {
				facade = textureGrad(glass_a,uv,dx,dy).rgb;
				if (lit) glow = textureGrad(lights_a,uv,dx,dy).rgb*vec3(.74,.73,.7);
			} else if (code==7) {
				facade = textureGrad(glass_b,uv,dx,dy).rgb;
				if (lit) glow = textureGrad(lights_b,uv,dx,dy).rgb*vec3(.8,.72,.58);
			} else {
				facade = textureGrad(housing,uv,dx,dy).rgb;
			}
			float value = dot(facade,vec3(.32,.57,.11));
			window = 1.-smoothstep(.22,.53,value);
			float glass = code==8 ? .12 : .44;
			// The office atlas includes *lit* rooms in its colour map.
			// Retain the mullions, suppress the tungsten patches on a
			// sunlit facade, and let the reflected street span many bays.
			if (code!=8 && !night) {
				float bay = smoothstep(.082,.242,value);
				float blinds = smoothstep(.42,.79,value);
				float band = .5+.5*cos(UV.y*2.0944+.9);
				band = mix(band,.5,smoothstep(.06,1.6,area.y));
				vec3 pane = mix(vec3(.092,.122,.154),vec3(.221,.293,.348),bay);
				pane += vec3(.09,.073,.051)*blinds+.028*band;
				facade = mix(pane,facade,.055+.18*twilight);
				window = mix(.25,.91,bay)-.14*blinds;
				glass = .19;
			}
			vec3 wash = mix(vec3(.32,.36,.41),vec3(.48,.51,.54),smoothstep(7.,62.,height));
			finish *= .102+.96*mix(facade,wash,distant*glass);
			glow *= powered*.75;
		} else {
			tower_finish(code,UV,area,powered,finish,window,glow);
		}
	} else if (code==1) {
		metal = .58;
	} else if (code>=2 && code<=4) {
		window = 1.;
		if (code!=2) glow = (code==3 ? vec3(.81,.51,.245) : vec3(.37,.55,.66))*powered*(.23+finish*.59);
	} else if (code==5 || code==12) {
		glow = finish*powered*(code==5 ? 1.22 : .91);
		hard = .36;
	} else if (code==9) {
		float shutter = cos(UV.y*67.)*(1.-smoothstep(.008,.082,area.y));
		finish *= .83+.16*shutter;
		metal = .19;
	} else if (code==10 || code==11) {
		vec2 grid = code==10 ? vec2(.71,1.53) : vec2(2.7,3.8);
		finish *= (.85+.27*grain)*(1.-.38*joint(UV*grid,area*grid));
		hard = code==11 ? .68 : .08;
	} else if (code==17) {
		// Along-wall UV in metres. Water follows the fall of the wall.
		// Iron oxides and lichen gather at the weeps and by the gutter.
		vec2 rock = textureGrad(crags,stone_uv,stone_x,stone_y).rg;
		float streak = textureGrad(crags,fall_uv,fall_x,fall_y).g;
		float toe = 1.-smoothstep(.48,1.69,UV.y);
		float moss = smoothstep(.45,.74,rock.g*.47+streak*.42+toe*.24);
		float runoff = smoothstep(.42,.77,streak)*smoothstep(.27,.65,rock.r+.15*toe);
		finish *= (.48+.44*rock.r+.38*grain) * (1.-.33*runoff-.09*toe);
		finish *= mix(vec3(1.),vec3(.49,.69,.36),moss);
		finish *= .91+.14*rock.g;
		if (wet) finish *= .71;
		hard = .09+.15*runoff;
	} else if (urban && code>=19 && code<=21) {
		// The public lane has no independent skylight beneath the same
		// deck. Its stripe, divider and asphalt share the racing lane's
		// surface datum and longitudinal fixture phase.
		chamber = salisbury_cover(UV.x);
		float pool = salisbury_pool(UV.x,area.x);
		vec3 indoor = vec3(0.);
		if (code==19) {
			vec3 aggregate_rgb = textureGrad(carriageway,UV*.2,
				vec2(dx.x*15.,dx.y*12.)*.2,vec2(dy.x*15.,dy.y*12.)*.2).rgb;
			finish = salisbury_asphalt(asphalt_tint*aggregate_rgb*(.73+.2*grain),aggregate_rgb.g,grain);
			indoor = salisbury_deck(UV.y,pool,salisbury_apron(UV.x,night,twilight))*(.62+.39*aggregate_rgb.g+.124*grain);
		} else if (code==20) {
			finish *= .67+.32*grain;
			indoor = finish*vec3(.628,.56,.467);
		} else {
			finish *= .71+.19*grain;
			indoor = finish*(vec3(.48,.431,.342)+vec3(.24,.14,.055)*pool
						+salisbury_apron(UV.x,night,twilight)*.84);
		}
		indoor *= salisbury_adaptation(CAMERA_POSITION_WORLD.xz,night,twilight);
		glow = mix(finish*vec3(.09,.102,.122)*sky_energy,indoor,chamber);
		if (code==19 && !night && !wet) {
			energy = mix(salisbury_daylight(energy,cover),energy,chamber);
			glow += salisbury_sky(finish,sky_energy,twilight,fresnel,cover)*(1.-chamber);
		}
		finish *= mix(vec3(wet ? .71 : 1.),vec3(.294,.265,.234),chamber);
		lamps *= 1.-chamber;
		hard = (wet ? .31 : .06)*(1.-chamber);
	} else if (code==18) {
		// Outside the portal, rain drains from the street down the joints.
		float gap = abs(mod(UV.x+2.8,5.6)-2.8);
		float seam = 1.-smoothstep(.009,.019+area.x,gap);
		float runoff = textureGrad(crags,fall_uv,fall_x,fall_y).g;
		float lip = 1.-smoothstep(.0,.38+.37*runoff,UV.y);
		float damp = (1.-smoothstep(0.,.47,gap))*runoff+.77*lip;
		finish *= (.76+.24*grain)*(1.-.53*seam-.22*damp);
		finish *= mix(vec3(1.),vec3(.82,.835,.77),lip);
		glow += finish*vec3(.106,.126,.149)*sky_energy*(1.-.4*lip);
		hard = wet ? .17 : .04;
	} else if (code>=13) {
		// Sectioned inside faces of the Salisbury Road underpass.
		chamber = 1.;
		if (code==13 || code==14) {
			glow = finish*(code==13 ? 1.45 : 1.8);
		} else {
			// The warm fittings are 0.8 m long and start at 1.6 m
			// past the portal. Their pools follow the surveyed curve.
			float lamp = salisbury_pool(UV.x,area.x);
			vec3 aperture = salisbury_apron(UV.x,night,twilight);
			float seam = abs(mod(UV.x+2.,4.)-2.);
			float form = (1.-smoothstep(.006,.015+.62*area.x,seam))
					*(.027/(.027+area.x));
			if (code==15) {
				// Dark granite kicker and rebound from the concrete parapet.
				// Wash the upper wall from above with a softer penumbra below.
				float base = smoothstep(.52,.99,UV.y);
				float bend = max(0.,4.1-UV.y);
				float beam = 1.-smoothstep(1.24,3.98,bend);
				float track = textureGrad(crags,fall_uv,fall_x,fall_y).g;
				float drip = (1.-smoothstep(.0,.34,seam))*track;
				float diffuse = (.846+.119*grain+.125*track)*(.6+.4*base)
						*(1.-.21*form-.15*drip)*(1.-.27*smoothstep(4.56,5.68,UV.y));
				finish *= diffuse*.23;
				// Vertical walls near an opening see more of the blue sky.
				// Only the daytime return changes. Keep the lamp pools and
				// warm sun at the horizon independent of that sky component.
				vec3 bounce = aperture*mix(vec3(.61,1.,1.54),vec3(1.),twilight);
				glow = COLOR.rgb*diffuse*(vec3(.463,.4,.32)
						+ vec3(.324,.198,.073)*lamp*(.48+.67*beam)
						+ bounce*(.302+.071*base));
				hard = .32;
			} else {
				// The axial lamp rail and amber service channels follow
				// each deck UV across the turn and through both portals.
				float lateral = abs(UV.y);
				float edge = abs(lateral-2.87);
				float trough = 1.-smoothstep(.107,.172+.58*area.y,edge);
				float casing = 1.-smoothstep(.016,.052+.65*area.y,abs(edge-.195));
				float return_light = 1./(1.+7.*lateral*lateral);
				float rim = .32/(.32+area.y);
				float tray = (.74+.413*grain)*(1.-.33*form)
						*(1.+rim*(.45*casing-.45*trough));
				finish *= .16*tray;
				glow = tray*(vec3(.153,.126,.102)
						+vec3(.293,.27,.205)*return_light
						+vec3(.212,.107,.038)*lamp/(1.+2.8*edge*edge)
						+aperture*.18);
				hard = .076;
			}
			float response = salisbury_adaptation(CAMERA_POSITION_WORLD.xz,night,twilight);
			finish *= response;
			glow *= response;
			lamps = vec3(0.);
		}
	} else {
		finish *= .91+grain*.16;
	}
	float polish = max(window,max(metal,hard));
	if (polish>.14 && (code<13 || district)) {
		// Reflect a sky opening only when the reflected ray clears the
		// opposite block. Dark soffits do not reflect a bright blue sky.
		float visible = smoothstep(-.16,.26,reflected.y);
		vec3 across = vec3(.094,.11,.123)*(night?.28:1.);
		if (city_uv.z>0.) {
			vec4 roof = textureLod(city_roofs,city_coord(wp.xz+reflected.xz*24.),0.);
			float wall = smoothstep(-1.,3.,roof.r*200.-wp.y-reflected.y*24.)*step(.012,roof.r);
			visible *= 1.-wall;
			across += wall*roof.g*vec3(.13,.11,.088)*(night?.31:1.);
		}
		if (district && code==22) {
			glass_horizon(reflected,wp,visible,across);
		}
		vec3 bank = textureLod(deck,sky_uv(reflected,to_sun),3.2).rgb;
		vec3 sky = sky_radiance(bank,reflected,to_sun,twilight)*sky_energy;
		vec3 outside = mix(across,sky,visible);
		float reflection = .23+.42*fresnel;
		if (urban && (code==6 || code==7) && !night) {
			reflection = .41+.32*fresnel;
		}
		if (district && code==22) {
			// Broad silver-blue sky reflection above the actual roof line.
			// Keep the low edge of the glass dark over the wooded hill.
			vec3 air = vec3(.764,.824,.878)*(night ? .06 : sky_energy);
			outside = mix(across,mix(sky,air,.31*(1.-twilight)),visible);
			reflection = 1.45+.14*fresnel;
		}
		if (district && code==29) reflection = .16+.39*fresnel;
		glow += outside*reflection*polish*(1.-.25*distant);
		finish *= 1.-.21*window;
	}
	// Diffuse light from the pavement and the sky on shaded faces.
	// The underpass has its own ceiling lights and reflected light.
	if (!night && (code<13 || code==17 || district)) {
		float back = 1.-smoothstep(-.27,.42,dot(n,to_sun));
		float openness = .54+.46*smoothstep(-.45,.7,n.y);
		float bounce = (.065+.32*back+.09*cover)*openness*(1.-.42*twilight);
		vec3 sky_fill = vec3(.61,.78,1.)*(.94-.28*cover);
		vec3 paving_fill = urban ? vec3(1.,.83,.665) : vec3(.72,.82,.57);
		vec3 spill = mix(paving_fill,sky_fill,clamp(.57+.36*n.y+.13*back,0.,1.));
		glow += finish*spill*(bounce*sky_energy);
		if (district && code>=23 && code<=27) {
			// Pale residential fins pick up light from the other towers.
			glow += finish*(1.-window)*vec3(.96,.939,.91)*back*sky_energy*.198;
		}
		if (district && code>=28) {
			// The shaded end walls face open sky across the valley.
			// Leave deep reveals and the underside of each slab darker.
			float open_side = back*openness*(1.-.43*twilight);
			vec3 diffuse = mix(finish,sqrt(max(finish,vec3(0.))),.35);
			glow += diffuse*vec3(.389,.456,.503)*(open_side*sky_energy);
			if (code==29) glow += vec3(.085,.129,.162)*window*open_side*sky_energy;
		}
		if (!urban && code==17) {
			vec3 diffuse = mix(finish,sqrt(max(finish,vec3(0.))),.32);
			glow += diffuse*vec3(.22,.24,.24)*(.71+.83*back)*sky_energy;
		}
		if (urban && height<6.5) {
			// Shop transoms and display lighting remain on by day.
			float light = code==5 ? .28 : (code==12 ? .21 : .0);
			glow += finish*(light*(.67+.33*back));
			if (code==3 || code==4)
				glow += (code==3 ? vec3(.095,.055,.025) : vec3(.044,.065,.083))
					*(1.-smoothstep(3.8,6.5,height))*(.56+.44*cover);
		}
	}
	if (!urban && beam_lens.w>0.) {
		glow += finish*survey_lamps(wp,n,vec2(.043,.175))*(1.-.74*window);
	} else if (urban && (code==18 || code==15)) {
		// Only the wall facing the race carriageway is reachable.
		// The fixed portal axis keeps the opposite wall behind the
		// concrete median dark even when a car turns across the road.
		vec2 inward = vec2(-salisbury_portals.y,salisbury_portals.x);
		if (dot(n.xz,inward)>.5) {
			glow += finish*survey_lamps(wp,n,vec2(.016,.063));
		}
	}
	if (night && district && code>=28) {
		vec3 base = mix(finish,sqrt(max(finish,vec3(0.))),.19);
		glow += base*vec3(.153,.207,.315)*(.96+.35*n.y);
		if (verge_uv.z>0.) lamps += verge_spill(wp,n)*(1.-.77*window);
	}
	ALBEDO = finish*energy*(wet && (code<13 || district) ? .89 : 1.);
	EMISSION = glow+finish*lamps*.71;
	METALLIC = metal;
	SPECULAR = (.23+.27*polish)*(1.-.76*cover)*(1.-.33*distant);
	ROUGHNESS = max(.18,(wet ? .69 : .86)-(.52-.12*distant)*polish);
	// The roof shields the opposing lane, walls and soffit from the sun.
	SPECULAR *= 1.-chamber;
	ROUGHNESS = mix(ROUGHNESS,.89,chamber);
}
