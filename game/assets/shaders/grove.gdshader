shader_type spatial;
render_mode unshaded, cull_disabled, alpha_to_coverage;
// The surface normals face out from the branch, not the camera. The bark
// and the dusting use separate responses to sun and overcast skylight.
#include "shop_light.gdshaderinc"
uniform sampler2D shop_spill : filter_linear, repeat_disable;
uniform sampler2D land_height : filter_linear, repeat_disable;
uniform bool hill_lamps = false;
uniform bool twisk = false;
uniform vec4 beam_lens = vec4(0.);
uniform vec3 beam_up = vec3(0.,1.,0.);
uniform vec4 beam_axis = vec4(0.);
uniform float beam_reach = 0.;
uniform bool harbour_lamps = false;
uniform bool viaduct_lamps = false;
uniform vec4 halo_uv = vec4(0.);
uniform sampler2D branch : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D dapple : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(.4,.76,.53);
uniform vec3 tone = vec3(1.0);
uniform float cloud_shadow = 0.;
uniform float twilight = 0.;
uniform float shutter_m = 0.;
uniform float blossom = 0.;
uniform bool rain;
uniform bool night;
uniform bool snow;
varying vec3 light;
varying vec3 accent;
varying vec3 place;
varying float tip;
varying float fade;
varying float variety;
varying float deposit;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	// Width is adjusted across the verge only. Inverse-transpose keeps
	// the canopy lighting correct on the resulting oblique bases.
	vec3 bx = MODEL_MATRIX[0].xyz;
	vec3 by = MODEL_MATRIX[1].xyz;
	vec3 bz = MODEL_MATRIX[2].xyz;
	vec3 wn = normalize(cross(by, bz) * NORMAL.x + cross(bz, bx) * NORMAL.y + cross(bx, by) * NORMAL.z);
	float distance_m = length(CAMERA_POSITION_WORLD-base);
	float phase = base.x*.363 + base.z*.272;
	variety = fract(phase*.818);
	float crown = smoothstep(.08,.92,VERTEX.y);
	float leaf = step(.5,UV2.x);
	float gust = sin(phase + 1.59*TIME) + .47*sin(2.17*TIME + phase*3.04 + VERTEX.y*3.26);
	VERTEX.x += gust * (.005+.004*leaf) * crown;
	VERTEX.z += .004 * sin(phase*.61+TIME) * crown;
	place = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// Fade out the weakest tips before a distant sector clears the view.
	fade = 1.-smoothstep(298.,391.,distance_m);
	tip = UV2.y;
	deposit = clamp(wn.y,0.,1.) * .51+tip*.41;
	float lambert = max(0.,dot(wn,sun_dir));
	float hemi = .50+.50*wn.y;
	float scatter = smoothstep(.66,1.,dot(normalize(place-CAMERA_POSITION_WORLD),sun_dir));
	vec3 fill = mix(vec3(.47,.574,.681),vec3(.52,.457,.523),twilight);
	vec3 beam = mix(vec3(1.,.94,.802),vec3(1.,.641,.31),twilight);
	vec3 key = beam*(.74*lambert + leaf*.114);
	light = fill*(.658+.47*hemi) + key*(rain?.26:1.0);
	light *= .66+.37*smoothstep(-.04,.66,VERTEX.y);
	accent = (night || rain) ? vec3(0.) : beam*(.143+.164*twilight)*scatter*leaf*tip*crown;
	if (night) light = vec3(.12,.17,.297)*(.81+.43*hemi);
	if (twisk) {
		// Broken sunlight reaches upper foliage. Sheltered leaves retain
		// cool sky fill and reflected light from nearby soil.
		if (!night) {
			float sky = (.42+.58*hemi)*(.36+.64*crown);
			light = mix(light,vec3(.72,.78,.83),.13) * (.76+.24*sky);
			light += vec3(.146,.166,.173)*sky + vec3(.056,.061,.065)*(1.-leaf);
			accent *= .67;
		} else {
			// Cool sky above the valley. Evaluate the closest lamp only on
			// the side of the tree facing it and under the lens elevation.
			light += vec3(.255,.305,.334)*(.46+.54*hemi);
			accent += vec3(.105,.139,.187)*(.46+.54*hemi)*(.61+.39*tip);
		}
		float headroom = 1.;
		if (beam_lens.w>0.) {
			vec3 ray = place-beam_lens.xyz;
			float span = length(ray);
			if (span<beam_reach) {
				vec3 dir = ray/max(span,.01);
				float cone = smoothstep(beam_axis.w,.98,dot(dir,beam_axis.xyz));
				float reach = 1.-smoothstep(7.,beam_reach,span);
				// Soft upper cutoff rolls with the car, including steep descents.
				float hood = 1.-smoothstep(.10,.39,dot(dir,beam_up));
				float lobe = cone*hood*reach*reach*(beam_lens.w/24.);
				headroom -= .52*smoothstep(.03,.38,lobe);
				vec3 spill = vec3(1.,.94,.82)*lobe*(.36+.76*max(0.,-dot(dir,wn)));
				light += 1.34*spill;
				accent += spill*(.36+.23*tip);
			}
		}
		if (night && halo_uv.z>0.) {
			vec4 beam_data = textureLod(street_halo,(place.xz-halo_uv.xy)*halo_uv.zw,0.);
			float dy = beam_data.a*512.-place.y;
			float vertical = smoothstep(-3.,2.,dy)*(1.-smoothstep(6.,14.,dy));
			float facing = clamp(dot(wn.xz,beam_data.gb*2.-1.),.0,1.);
			float wash = beam_data.r*vertical*headroom;
			vec3 pool = vec3(1.,.698,.384)*wash*(.42+.75*facing);
			light += pool*1.42;
			accent += pool*(.27+.23*tip);
		}
	}
	if (viaduct_lamps && night) {
		// Open sky on upper branches, bounce on the underside. Only the C1
		// field carries the baked strength of a nearby carriageway lamp.
		float edge = leaf * tip * (.44+.56*hemi);
		vec3 pool = vec3(.84,.59,.317) * COLOR.a * (.63+.52*(1.-hemi));
		light += pool + vec3(.145,.175,.222)*(.41+.67*hemi);
		accent += vec3(.126,.195,.239)*edge + pool*(.153+.31*edge);
	}
	if (halo_uv.z > 0.0 && !twisk) {
		vec2 parcel = (place.xz - halo_uv.xy) * halo_uv.zw;
		// On the hillside the lamps are measured above the local pavement.
		float above = place.y;
		if (hill_lamps) above -= textureLod(land_height,parcel,0.).b*127.5;
		vec3 pool = lamp_wash(parcel, above);
		if (harbour_lamps && night) {
			// Sample towards the exposed side of each branch. GBA holds
			// the colour of low window and sign lighting in this district.
			vec4 near_light = textureLod(street_halo,parcel+wn.xz*halo_uv.zw*1.3,0.);
			float low = 1.-smoothstep(2.4,8.7,above);
			float sky = (.42+.58*hemi)*(.68+.32*crown);
			float edge = mix(.65,.37+.63*tip,leaf);
			// Estimate how much of the low sky is visible to this side
			// of the trunk, using the height of the opposing facade.
			float roof = textureLod(land_height,parcel+wn.xz*halo_uv.zw*17.,0.).r*200.;
			float open_sky = 1.-smoothstep(1.,18.,roof-place.y);
			vec3 bounce = vec3(.21,.283,.401)*sky;
			vec3 shop = near_light.gba*low;
			float wood = (1.-leaf)*(.54+.46*(1.-abs(wn.y)));
			// A trunk facing the lamp catches a narrow, much warmer return
			// than the upper leaves. Leave the opposite surface in cool fill.
			vec3 bank = shop + lamp_return*near_light.r*low;
			light += bounce + shop*1.34 + wood*(.21 + bank*1.5);
			accent += bounce*edge*(.21+.17*hemi) + bank*(.16+.58*wood);
			// Cool indirect light on wet bark in the gaps between lamps.
			// Keep warm pools and the underside of the crown distinct.
			float gap = 1.-smoothstep(.02,.35,max(bank.r,bank.b));
			float relief = mix(.31,1.,open_sky)*(.54+hemi)*gap;
			accent += vec3(.13,.17,.235)*relief*(wood+.16*edge*leaf);
		}
		if (!hill_lamps) {
			vec3 display = textureLod(shop_spill,parcel,0.0).rgb;
			pool += display * (night ? 1.2 : .32) * (1.0-smoothstep(2.5,7.0,above));
		}
		// A light at the kerb reaches leaves from underneath the crown.
		light += pool * (1.06 + 1.02*(1.0-hemi));
		accent += pool * (.076+.23*tip) * (.59+.41*leaf);
	}
}

void fragment() {
	// At glancing angles a coarse mip can average an entire spray with
	// adjacent bark. Keep its silhouette inside the original atlas tile.
	float speed = clamp(shutter_m * 7.3 / max(4.5,-VERTEX.z),.0,1.4);
	vec4 texel = texture(branch, UV, speed - .12);
	float leaf = step(.5,UV2.x);
	float needle = step(1.5,UV2.x);
	vec2 local = vec2(UV.x * (1024.0 / 384.0) - (1.0 - needle), UV.y) * 2.0 - 1.0;
	float rim = dot(local, local);
	// Fade thin slivers before their coarse mip becomes a solid wedge.
	vec2 dx = dFdx(local), dy = dFdy(local);
	float area = abs(dx.x * dy.y - dx.y * dy.x);
	float aspect = area / max(dot(dx, dx) + dot(dy, dy), .000001);
	float coverage = texel.a * (1.0 - smoothstep(.62, .97, rim));
	coverage *= smoothstep(.047, .2, aspect);
	float grey = dot(texel.rgb,vec3(.299,.572,.129));
	vec3 base = mix(texel.rgb,vec3(grey),.11);
	vec3 bark = base*vec3(1.49,1.224,.934) + vec3(.063,.061,.071);
	vec3 leaves = base * mix(vec3(.837,.921,.781),vec3(.556,.868,.722),needle);
	leaves *= mix(vec3(.76,.83,.866),vec3(1.23,1.164,1.004),variety);
	float flower = blossom * (1.-needle)*smoothstep(.128,.341,grey);
	leaves = mix(leaves,vec3(1.0,.733,.801)*(.72+grey*.63),flower);
	vec3 colour = mix(bark,leaves,leaf)*COLOR.rgb*tone;
	if (twisk) {
		float value = dot(colour,vec3(.24,.60,.16));
		vec3 olive = vec3(1.04,1.,.83);
		vec3 laurel = vec3(.848,1.03,.97);
		colour = mix(colour,value*mix(laurel,olive,variety),.27+.06*leaf);
		colour *= mix(vec3(.925,.945,.986),vec3(.954,.936,.926),leaf);
	}
	if (snow) {
		// A ridge of snow rests on the upper side of each needle spray.
		// Dark gaps between pads and the dry vertical trunk remain visible.
		// Needle colour and drooping tips define accumulation without
		// stretching a horizontal texture across the vertical sprays.
		float spray = texture(dapple, UV*vec2(1.087, .565)+variety).r;
		float snow_line = deposit + .236*grey + .253*spray + .065*variety;
		float cover = smoothstep(.60,.895, snow_line);
		vec3 ice = mix(vec3(.514,.639,.747),vec3(.927,.957,.988),smoothstep(.38,.84,deposit+.133*spray));
		colour = mix(colour*vec3(.673,.832,.89), ice, cover*leaf*.97);
	}
	// Backlit broad leaves still receive skylight through the canopy.
	vec3 skylight = vec3(.034,.051,.041) * leaf * (1.0 - needle) * (night ? 0.0 : .83 - twilight*.38);
	vec3 result = (colour + skylight) * light * mix(.97,tip,leaf) + accent * (.23+grey);
	if (twisk && !night) {
		// Transmitted sky light reaches the underside of each spray.
		vec3 overcast = mix(vec3(.062,.086,.061),vec3(.068,.054,.049),twilight);
		vec3 bounce = sqrt(max(colour,vec3(.0))) * vec3(.164,.186,.146);
		result += (overcast+(.48+.31*variety)*bounce)*leaf*(1.-.68*clamp(light.g,0.,1.));
	}
	if(cloud_shadow>.0) {
		float cloud = texture(dapple,place.xz*.0038+TIME*vec2(.002,-.001)).r;
		result *= 1.-vec3(1.,.91,.74)*smoothstep(.34,.68,cloud)*cloud_shadow;
	}
	if (rain) result *= vec3(.754,.854,.911);
	if (night) result += vec3(.011,.023,.042)*leaf*tip;
	ALBEDO = result;
	ALPHA = mix(1.,coverage,leaf)*fade;
	ALPHA_SCISSOR_THRESHOLD = .31;
	ALPHA_ANTIALIASING_EDGE = .19;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(branch, 0));
}
