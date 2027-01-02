shader_type spatial;
#include "tunnel_light.gdshaderinc"
#include "street_profile.gdshaderinc"
#include "horizon.gdshaderinc"
#include "road_lisboa.gdshaderinc"
#include "road_melco.gdshaderinc"
#include "hk_road.gdshaderinc"
#include "salisbury.gdshaderinc"
#include "c1_road.gdshaderinc"
uniform sampler2D reflection_sky : source_color, filter_linear_mipmap, repeat_enable;
// Scanned asphalt (albedo / normal / roughness, CC0 Poly Haven "asphalt_02") + painted lines.
// UV.x = lateral metres from the centre line, UV.y = metres along the road.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dapple : filter_linear_mipmap, repeat_enable;
uniform float shutter_m = 0.0;
uniform float half_width = 3.5;
uniform float rail_offset = 4.35;
uniform float post_spacing = 4.0;
uniform float post_origin = 0.0;
uniform bool solid_wall = false;
uniform float rail_cast = 0.0;
uniform sampler2D road_shade : filter_linear_mipmap, repeat_disable;
#include "road_shadow.gdshaderinc"
varying vec2 light_slope;
#include "canopy_reflection.gdshaderinc"
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform float shade_strength = 0.0;     // baked leaf-shadow fallback when real-time shadows are off
uniform float tile = 0.2;               // 1 / metres per texture repeat
uniform vec3 albedo_tint = vec3(1.0);
uniform vec3 centre_color = vec3(0.86, 0.5, 0.08);
uniform bool golden_hour = false;
uniform float twilight = 0.0;
uniform bool night_markings = false;
uniform float packed_snow = 0.0;
uniform float rough_scale = 1.0;         // < 1 = damp, glossy road (city)
uniform float centre_dash = 0.0;        // 1 = dashed centre line (city), 0 = solid
uniform float centre_line = 1.0;        // 0 = no centre line (race circuit)
uniform float paint = 1.0;              // 0 = unmarked road (gravel rally stage)
uniform sampler2D shop_lights : filter_linear, repeat_disable;
uniform vec2 street = vec2(0.0);   // wall setback, inverse length of the light strip
uniform float puddles = 0.0;            // 0..1 share of the surface holding standing water (wet city street)
// WetLighting supplies the same nearby lamp heads to asphalt and clear coat.
uniform vec3 lamp_positions[8];
uniform int lamp_count = 0;
uniform vec3 lamp_colour = vec3(1.0);
uniform float cloud_shadow = 0.0;
uniform bool raining = false;
uniform bool rain_detail = true;
uniform vec3 tail_left;
uniform vec3 tail_right;
uniform bool braking = false;
uniform vec4 traffic_left = vec4(0.0);  // xyz, intensity (0 when no local car)
uniform vec3 traffic_right;
varying vec3 wp;
// Distance around the lap, remaining preview, speed warning, opacity.
uniform vec4 guide = vec4(0.0);
uniform float guide_lap = 0.0;
varying vec3 line_sample;

// Reflect an area light in the local road plane. Cross-slope roughness gives
// the ribbon its width, longitudinal roughness stretches it towards the eye.
float glint(vec3 delta, vec3 n, vec3 tangent, vec3 side, float slope, float ripple, float width, float scatter) {
	float along = dot(delta, tangent);
	float across = dot(delta, side);
	float height = dot(delta, n);
	float spread = width + max(along, 0.0) * 0.014;
	float dx = (across + ripple * spread) / spread;
	float dy = (height - along * slope) / scatter;
	float spec = 1.0 / (1.0 + dx * dx);
	return spec * spec * smoothstep(-0.15, width, along) * smoothstep(0.0, 0.45, height) / (1.0 + dy * dy);
}
void vertex() {
	wp = VERTEX;
	// Project a vertical metre onto this particular road plane. Normal,
	// tangent and track distance come from the same samples as the rails.
	vec3 along = cross(NORMAL, TANGENT);
	light_slope = vec2(dot(TANGENT, to_sun), dot(along, to_sun)) / max(0.13, dot(NORMAL, to_sun));
	line_sample = vec3((COLOR.r - 0.5) * 4.0, COLOR.gb);
}
uniform bool variable_width = false;
uniform int hk_route = 0;
uniform vec2 harbour_span = vec2(0.);
// On Guia, crown_map stores the world-space pavement survey. The
// off-course shoulder has no address in the timed centreline atlas.
uniform vec3 apron_sun = vec3(0.0);
uniform vec2 open_limits = vec2(-10.0);
uniform float grid_metres = -10.0;
void fragment() {
	float barrier = variable_width ? UV2.y : rail_offset;
	float painted = variable_width ? barrier - 0.24 : half_width;

	bool apron = variable_width && COLOR.a < .1;
	float x = UV.x;
	float forward_s = abs(UV.y-post_origin);
	float lateral_sign = post_origin>1. ? -1. : 1.;
	// Lisboa widens the hotel side, Melco opens the inside of the U.
	// Both use the same fixed, signed survey independent of race direction.
	bool melco = variable_width && hk_route==0 && forward_s>4500. && forward_s<4660.;
	float extension = variable_width && hk_route==0 && !apron ? (1.-COLOR.a)*16. : 0.;
	float extended_side = melco ? lateral_sign : -lateral_sign;
	barrier += x*extended_side>0. ? extension : 0.;
	if (variable_width) painted = barrier-.24;
	// Fade the left gutter at the physical end of the steel beam.
	float opening = (!apron && variable_width && x*lateral_sign < 0.)
		? smoothstep(open_limits.x-.75,open_limits.x,forward_s)*(1.-smoothstep(open_limits.y,open_limits.y+.75,forward_s)) : 0.;
	vec2 uv = UV * tile;
	// Break up visible repetition: blend a second, differently scaled/offset sample by a slow mask.
	vec2 uv2 = UV * tile * 0.61 + vec2(0.37, 0.19);
	float pick = smoothstep(0.35, 0.65, texture(dapple, wp.xz * 0.006 + vec2(0.5, 0.2)).r);
	// Only filter the aggregate. Paint, guidance and markings keep full resolution.
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float span = shutter_m * tile * (1.0 - smoothstep(6.0, 22.0, -VERTEX.z));
	dy.y += sign(dy.y) * span * 0.61;
	vec3 tex = mix(textureGrad(albedo_tex, uv, dx, dy).rgb, textureGrad(albedo_tex, uv2, dx * 0.61, dy * 0.61).rgb, pick);
	float broad = texture(albedo_tex, UV * 0.017).g;
	// The expressway was resurfaced in long lifts. Do not enlarge
	// mountain asphalt repairs to the same two cracks on every viaduct.
	if (hk_route==3) broad = mix(.456,broad,.16);
	vec3 col = tex * albedo_tint * (0.62 + 0.5 * broad);
	float lane = 1.0 - smoothstep(0.3, 1.0, abs(abs(x) - 1.7));
	col *= 1.0 - mix(0.13, 0.23, packed_snow) * lane;                                        // rubbered-in tyre lanes
	// Dust and old oil collect where nobody drives: along both edges and in a faint strip mid-lane.
	float gutter = smoothstep(painted - 0.018, painted + 0.018, abs(x));
	float verge = smoothstep(painted - 1.15, painted - 0.1, abs(x));
	gutter *= 1.-opening;
	verge *= 1.-opening;
	float grit = texture(dapple, wp.xz * 0.05 + vec2(0.61, 0.27)).r;
	col = mix(col, col * vec3(0.74, 0.71, 0.66), verge * (0.45 + 0.4 * grit));
	// Aggregate in the two polished wheel paths, broken by the albedo.
	float tracks = 1.0 - smoothstep(0.06, 0.49, abs(abs(abs(x) - 1.74) - 0.72));
	tracks *= (0.43 + 0.57 * grit) * (1.0 - packed_snow);
	col *= 1.0 - 0.115 * tracks;
	float wear = 0.64 + 0.95 * tex.g;                                  // paint wears where the stone shows
	// Filter both stripes in pixel space. Fixed-width edges crawl as the horizon approaches.
	float aa = clamp(0.55 * fwidth(x), 0.018, 0.24);
	float edge = (1.0 - smoothstep(0.085 - aa, 0.085 + aa, abs(abs(x) - (painted - 0.28)))) * clamp(wear, 0.0, 1.0);
	float end_aa = clamp(fwidth(UV.y) / 18.0, 0.002, 0.25);
	float raw_width = max(.001,fwidth(UV.y));
	float street_yellow = 0.;
	vec4 cross_section = vec4(0.);
	float dash = mix(1.0, 1.0 - smoothstep(0.2 - end_aa, 0.2 + end_aa, abs(fract(UV.y / 9.0 + 0.3) - 0.5)), centre_dash);
	float centre = (1.0 - smoothstep(0.09 - aa, 0.09 + aa, abs(x))) * clamp(wear, 0.0, 1.0) * dash * paint * centre_line;
	if (variable_width) {
		float lanes = smoothstep(5.15, 6.1, barrier);
		float lane = 1.0-smoothstep(.079-aa,.079+aa,abs(abs(x)-barrier*.48));
		centre = mix(centre, lane * dash * paint * min(wear,1.0), lanes);
		edge = max(edge, smoothstep(5.0, 5.8, barrier) * (1.0-smoothstep(.062-aa,.062+aa,abs(abs(x)-barrier+.76))));
		if (hk_route == 1) {
			// Solid twin centre lines follow both ramps into the underpass.
			float pair = hk_line(abs(x)-.113,.056,aa);
			float tube = smoothstep(94.,110.,forward_s)*(1.-smoothstep(456.,478.,forward_s));
			vec2 ink = hk_junction(x*lateral_sign,forward_s,aa,raw_width);
			// Reserve the first few metres beyond the grid for timing.
			// A crossing occupied this footprint before the road was closed.
			ink *= smoothstep(7.,9.,abs(UV.y-grid_metres));
			float junction = smoothstep(.014,.115,ink.r);
			street_yellow = clamp((ink.r-.125)*1.225,0.,1.)*clamp(wear,0.,1.);
			centre = max(ink.g,mix(centre,pair*clamp(wear,0.,1.),tube)*(1.-junction));
			edge *= 1.-junction;
			col = salisbury_asphalt(col,tex.g,grit);
		} else if (hk_route == 2) {
			cross_section = hk_section(forward_s);
			vec2 lines = twisk_lines(cross_section,x*lateral_sign,forward_s,barrier,aa,raw_width);
			col = hk_pavement(col,cross_section,x*lateral_sign,forward_s,barrier,aa,raw_width,tex.g,grit);
			centre = lines.x*clamp(wear,0.,1.);
			edge = lines.y*clamp(wear,0.,1.);
		} else if (hk_route == 3) {
			vec2 foot = vec2(aa,.5*raw_width);
			vec3 ink = c1_paint(x*lateral_sign,forward_s,barrier,foot);
			col = c1_surface(col,x*lateral_sign,forward_s,foot,grit,tex.g);
			centre = ink.x*clamp(wear,0.,1.);
			edge = ink.y*clamp(wear,0.,1.);
			street_yellow = ink.z*clamp(wear,0.,1.);
		} else if (melco) {
			float printed = smoothstep(4506.,4515.,forward_s)*(1.-smoothstep(4630.,4641.,forward_s));
			centre *= 1.-printed;
			edge *= 1.-printed;
			// The open junction is laid in lighter, fine-grained asphalt.
			vec3 junction = vec3(.347,.318,.294)*(.77+.68*tex.g+.12*grit);
			col = mix(col,junction,.57*printed);
		} else if (apron) {
			// The old Amizade lanes reappear past the mouth. Two pairs
			// of fading brake marks lead to the wider stopping area.
			float run = -wp.x-652.;
			float old = smoothstep(1.,15.,run);
			edge *= old;
			centre *= .55*old;
			float track_a = wp.z+295.37-4.6*smoothstep(2.,62.,run);
			float track_b = wp.z+293.45-1.65*smoothstep(14.,43.,run);
			float rub = lisboa_strip(abs(track_a)-.795,.131,aa+end_aa);
			float slip = lisboa_strip(abs(track_b)-.825,.112,aa+end_aa);
			float lock = rub*(1.-smoothstep(45.,72.,run))+.7*slip*(1.-smoothstep(14.,39.,run));
			col *= 1.-clamp(lock,0.,1.)*smoothstep(-4.,7.,run)*(.21+.43*grit);
		} else if (hk_route == 0) {
			float reserve = smoothstep(1817.,1822.,forward_s)*(1.-smoothstep(1890.,1897.,forward_s));
			edge *= (1.-reserve*step(0.,x*lateral_sign))*(1.-opening);
			centre *= smoothstep(1.9,3.7,abs(forward_s-1860.92));
		}
	}
	edge *= paint;
	col = mix(col, vec3(0.84, 0.84, 0.79), edge * 0.94);
	col = mix(col, centre_color, centre * 0.9);
	if (hk_route == 1 || hk_route == 3) {
		col = mix(col,vec3(.99,.696,.074),street_yellow);
		edge = max(edge,street_yellow);
	}
	float rubber = 0.0;
	if (variable_width && !apron) {
		// A few tenths of a metre of scatter around the actual path. Brake
		// marks feather into a wider polished arc at the apex. These persist
		// when the optional driving guide is switched off.
		vec2 tyre_uv = vec2(x*.31,UV.y*.008);
		float patch = texture(dapple,tyre_uv).r;
		float turn = line_sample.z;
		float racing = line_sample.x * mix(1.,min(1.82,(barrier-1.46)/1.55),turn);
		float arc = x-racing + .28*(patch-.5);
		float wheel = abs(abs(arc)-.81);
		float mark = 1.0-smoothstep(.034,.19+aa,wheel);
		float rubber_lane = 1.0-smoothstep(.16,.87+aa,wheel);
		float old_line = abs(abs(arc+.68-.35*turn)-.83);
		float scrub = 1.-smoothstep(.022,.094+aa,old_line);
		float trail = .52*mark*smoothstep(.29,.69,patch)+.42*scrub*turn;
		rubber = line_sample.y * (.54 + .46*grit) * (.16+.84*turn) * (.55*rubber_lane + trail);
		col *= 1.0 - min(.49,rubber*.66);
		tracks = max(tracks,rubber);
		// This paint shares the road normals, sun, rubber wear, wet film
		// and aid overlay. Compute filter widths before the local branch.
		float m = forward_s;
		if (hk_route == 0 && m>1804. && m<1898.) {
			float across = post_origin>1. ? -x : x;
			vec4 surface = lisboa_surface(col,vec2(across,m),barrier,vec2(aa,end_aa*9.),tex.g,grit,rubber);
			col = surface.rgb;
			edge = max(edge,surface.a);
		} else if (melco) {
			vec4 surface = melco_surface(col,wp.xz,x*lateral_sign,m,vec2(aa,raw_width*.5),grit,wear,rubber);
			col = surface.rgb;
			edge = max(edge,surface.a);
		}
		// Three rows of half-metre squares on the timed line. Filter to
		// their mean at grazing angles, including on the approach to lap 2.
		vec2 grid = vec2(x,UV.y-grid_metres)*2.0;
		vec2 footprint = max(fwidth(grid),vec2(.008));
		vec2 band = abs(fract(grid*.5)-.5);
		vec2 side = smoothstep(vec2(.25)-.25*footprint,vec2(.25)+.25*footprint,band);
		float even = mix(side.x,1.0-side.x,side.y);
		even = mix(even,.5,smoothstep(.45,1.3,max(footprint.x,footprint.y)));
		float extent = min(1.75,footprint.y*.50);
		float line = (1.0-smoothstep(1.5-extent,1.5+extent,abs(grid.y))) * (1.0-verge*.76);
		vec3 chalk = mix(vec3(.033,.036,.041),vec3(.83,.815,.76),even);
		float pigment = clamp(.59 + tex.g*1.47 + .18*grit - .22*tracks, .5, .96);
		col = mix(col,chalk*(.76 + .68*tex.g),line*pigment);
		edge = max(edge,line*even*pigment);
	}
	// The gutter is continuous in track metres. Cast the same shadow over
	// both surfaces so a guard rail never looks pasted on the verge.
	float seam = abs(mod(UV.y - post_origin + 0.5 * post_spacing, post_spacing) - 0.5 * post_spacing);
	float joint = 1.0 - smoothstep(0.012, 0.034 + min(0.21, end_aa * 10.0), seam);
	float near_detail = 1.0 - smoothstep(0.012, 0.055, end_aa);
	float lip = abs(abs(x) - painted - 0.045);
	float drain = 1.0 - smoothstep(0.006, 0.052 + aa * 0.75, lip);
	float rail_dist = abs(abs(x) - barrier);
	float contact = 1.0 - smoothstep(0.0, solid_wall ? 0.35 : 0.20, rail_dist);
	float post = 1.0 - smoothstep(0.025, 0.24 + aa, length(vec2(rail_dist, seam)));
	vec3 slab = albedo_tint * (0.155 + 0.53 * tex.g + 0.058 * grit) * vec3(0.97, 0.94, 0.89);
	slab *= mix(vec3(1.0), vec3(0.76, 0.8, 0.87), UV2.x);
	slab *= 1.0 - 0.25 * joint * near_detail - 0.51 * drain - 0.20 * contact - 0.38 * post;
	col = mix(col, slab, gutter * paint);
	float shade = texture(dapple, wp.xz * 0.03).r;
	if (crown_uv.z > 0.0 && shade_strength > 0.0) {
		vec2 hit = wp.xz + to_sun.xz * (7.5 / max(to_sun.y, 0.24));
		float cover = texture(crown_map, (hit - crown_uv.xy) * crown_uv.z).r;
		shade = smoothstep(0.045, 0.72, cover) * (0.86 + 0.96 * smoothstep(0.15, 0.75, shade));
	}
	float shade_amount = shade * shade_strength;
	// World-aligned crossed leaves and buildings, projected offline onto
	// this exact grade. Keep filtering inside each strip's four-row apron.
	float blocked = 0.0;
	// Macau's large static meshes are excluded from the dynamic depth
	// pass. The baked occluders are still needed with live car shadows.
	if ((rail_cast > 0.0 || street_relief || hk_route != 0) && shade_layout.x != 0.0) {
		vec2 strip_uv = road_shadow_uv(UV.y,x);
		float lod = clamp(log2(1.0 + end_aa * 48.0), 0.0, 2.0);
		// Blend to the actual block where the hotel side extends beyond
		// the 10 m strip. Keep the inside and the racing line unchanged.
		float broad = 0.;
		if (apron) {
			broad = 1.;
		} else {
			blocked = textureLod(road_shade, strip_uv, lod).r;
			if (melco) {
				broad = smoothstep(4.32,4.93,x*lateral_sign);
			} else if (open_limits.y > 0. && wp.x < -623. && wp.z > -341. && wp.z < -280.) {
				broad = smoothstep(3.5,4.4,-x*lateral_sign) * smoothstep(-341.,-332.,wp.z)
					* smoothstep(623.,633.,-wp.x);
			}
		}
		if (broad > 0.) {
			vec3 horizon = textureLod(crown_map,parcel_uv(wp.xz),0.).gba;
			blocked = mix(blocked,smoothstep(.35,3.2,dot(horizon,apron_sun)*255.-wp.y),broad);
		}
		// A leaf extinguishes direct light, but cool diffuse skylight remains.
		float penumbra = blocked * (1.0 - blocked);
		blocked += penumbra * (grit - 0.50) * 1.45;
		shade_amount = mix(0.41, 0.457, twilight) * blocked * (1.0 - 0.50 * packed_snow);
	}
	if (rail_cast > 0.0) {
		// The 0.40–0.73 m W beam has an open lower section, interrupted
		// only by its posts. Concrete barriers cast a solid shadow.
		float across = abs(light_slope.x);
		float sun_edge = variable_width ? UV2.y + (light_slope.x*extended_side>0. ? extension : 0.) : barrier;
		float dist = sun_edge - sign(light_slope.x) * x;
		float penumbra = aa + 0.027 + 0.012 * across;
		float high = (solid_wall ? 0.85 : 0.73) * across;
		float low = solid_wall ? 0.0 : 0.40 * across;
		float strip = smoothstep(low - penumbra, low + penumbra, dist)
			* (1.0 - smoothstep(high - penumbra, high + penumbra, dist));
		float h = (dist + 0.08) / max(0.09, across);
		float at = UV.y - post_origin + light_slope.y * h;
		float spacing = abs(mod(at + 0.5 * post_spacing, post_spacing) - 0.5 * post_spacing);
		float rod = (1.0 - smoothstep(0.025, 0.095 + aa, spacing)) * near_detail;
		rod *= smoothstep(-0.04, 0.04, h) * (1.0 - smoothstep(0.66, 0.8, h));
		float rail = max(strip, solid_wall ? 0.0 : rod) * smoothstep(0.02, 0.21, across);
		if (hk_route == 2) {
			int form = int(cross_section.g)/(light_slope.x*lateral_sign<0. ? 1 : 4)%4;
			if (form!=1) rail *= .12;
		}
		if (variable_width && hk_route == 0) {
			// The steel posts stand 20 cm outside the rail. Their shadows
			// end at the elbow and meet the upper tension wire.
			float z = (dist + .20) / max(.09,across);
			float station = UV.y - post_origin + light_slope.y*z;
			float gap = abs(mod(station+.5*post_spacing,post_spacing)-.5*post_spacing);
			float delta = clamp(aa + end_aa + .023,.03,.23);
			float pole = (1.-smoothstep(.018,.047+delta,gap)) * min(1.,.073/delta);
			float cable = (1.-smoothstep(.008,.034+delta,abs(z-2.94))) * .38;
			float top = 1.-smoothstep(2.94,3.05,z);
			float side = sign(light_slope.x) * (post_origin>1. ? -1. : 1.);
			bool divider = side>0. && abs(station)>4568. && abs(station)<4620.;
			if (!divider) rail = max(rail,max(pole*top,cable)*.72*near_detail*smoothstep(.04,.28,across));
			if (!apron && side<0. && abs(station)>open_limits.x && abs(station)<open_limits.y) rail = 0.;
		}
		shade_amount = max(shade_amount, rail * rail_cast);
	}
	shade_amount *= 1.0 - UV2.x;
	col *= 1.0 - vec3(1.14, 0.97, 0.68) * shade_amount;
	// Keep the illuminated side distinct from the cooler ambient return.
	if (shade_layout.x != 0.0) {
		col *= mix(vec3(1.0), vec3(1.16, 1.13, 1.07), (1.0 - UV2.x) * (1.0 - packed_snow));
	}
	// Road and bank share a world-space cloud layer, independent of the chase camera.
	if (cloud_shadow > 0.0) {
		float cloud = texture(dapple, wp.xz * 0.0038 + TIME * vec2(0.002, -0.001)).r;
		col *= 1.0 - vec3(1.0, 0.91, 0.74) * smoothstep(0.34, 0.68, cloud) * cloud_shadow;
	}
	ALBEDO = col;
	EMISSION = vec3(0.0);
	if (hk_route==2 && !night_markings) {
		// A hill can hide the sun for hundreds of metres. Diffuse skylight
		// still returns from the aggregate and lane paint under the canopy.
		float indirect = blocked*(1.-UV2.x)*(raining ? .74 : 1.);
		vec3 sky_fill = mix(vec3(.305,.365,.415),vec3(.324,.253,.205),twilight);
		EMISSION += sky_fill * mix(col,sqrt(max(col,vec3(0.))),.35) * indirect;
	}
	if (street_relief && blocked > .0) {
		// Indirect skylight in the Guia street canyon. Keep the scanned
		// surface and paint underneath, without restoring the sun glint.
		vec3 bounce = mix(vec3(.26,.307,.39),vec3(.30,.24,.238),twilight);
		EMISSION += bounce * col * blocked * (1.0 - UV2.x);
	}
	if (night_markings) {
		// The glass beads in the paint return a soft highlight towards the driver.
		// Fade beyond headlamp range and preserve worn stripes and unmarked gravel.
		float range_m = length(VERTEX);
		float bounce = smoothstep(7.0, 22.0, range_m) * (1.0 - smoothstep(48.0, 92.0, range_m));
		EMISSION = (vec3(0.28, 0.27, 0.24) * edge + centre_color * 0.12 * centre) * bounce;
	}
	NORMAL_MAP = mix(textureGrad(normal_tex, uv, dx, dy).rgb, textureGrad(normal_tex, uv2, dx * 0.61, dy * 0.61).rgb, pick);
	// Fine aggregate still reads near the tyres. At a grazing angle soften it before it sparkles.
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float grain = mix(0.15, 0.68, smoothstep(0.06, 0.45, facing)) * (1.0 - 0.35 * packed_snow);
	NORMAL_MAP_DEPTH = grain;
	ROUGHNESS = clamp(mix(texture(rough_tex, uv).r, texture(rough_tex, uv2).r, pick) * 0.95 + 0.25 * max(edge, centre), 0.0, 1.0);
	ROUGHNESS *= rough_scale * (1.0-.17*rubber);
	// Worn asphalt shines at a low angle (the bright band you see down a sunlit road); the dusty
	// verge stays dull.
	float graze = pow(1.0 - facing, 3.0);
	ROUGHNESS = max(0.23, ROUGHNESS * (1.0 - 0.2 * graze * (0.4 + 0.6 * lane) * (1.0 - verge)));
	SPECULAR = 0.45;
	// Soft sky return at grazing angles, limited to the smoother aggregate.
	float polish = graze * (0.34 + 0.66 * tracks) * (1.0 - verge) * paint;
	ROUGHNESS = max(0.23, ROUGHNESS - 0.065 * polish + 0.13 * gutter);
	float sky_return = polish * rail_cast * (1.0 - UV2.x) * max(0.0, 1.0 - 1.65 * shade_amount);
	EMISSION += mix(vec3(0.105, 0.15, 0.23), vec3(0.21, 0.105, 0.09), twilight) * sky_return;
	if (golden_hour) {
		// Low sun glances off the worn lanes. The direct highlight follows actual tree shadows.
		float polished = graze * (0.52 + 0.48 * lane) * (1.0 - verge) * paint;
		ROUGHNESS = mix(ROUGHNESS, 0.35, polished);
		NORMAL_MAP_DEPTH *= 1.0 - 0.32 * polished;
		SPECULAR += 0.18 * polished;
		// The grazed glint travels with the view, not the centre line. The
		// directional light handles the high preset with its real shadow map.
		bool dry_guia = variable_width && hk_route == 0 && puddles == 0.0;
		if (rail_cast > 0.0 || dry_guia) {
			vec3 view_ray = normalize(wp - CAMERA_POSITION_WORLD);
			vec3 plane = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
			vec3 reflected = reflect(view_ray, plane);
			float spread = 0.0;
			if (dry_guia) {
				// On dry Guia straights the sun and both rows of lights can
				// coincide. Keep the warm sheen but resolve the painted lines
				// through it. Only broaden the lobe looking into the sun.
				float direct = smoothstep(.88,.985,dot(reflected, to_sun));
				spread = direct * smoothstep(.19,.72,graze);
				ROUGHNESS = mix(ROUGHNESS, max(ROUGHNESS,.446+.044*grit),spread);
				SPECULAR *= 1.-.38*spread;
			}
			if (rail_cast > 0.0) {
				float side_error = dot(reflected.xz, vec2(to_sun.z, -to_sun.x));
				float slope_error = reflected.y - to_sun.y;
				float band = 1.0 / (1.0 + side_error * side_error * 132.0 + slope_error * slope_error * 18.0);
				band *= 1.-.48*spread;
				float lit = (1.0 - smoothstep(0.02, 0.43, shade_amount)) * (1.0 - UV2.x);
				float marking = max(edge, centre);
				lit *= (1.0 - 0.8 * marking) * (solid_wall ? 0.42 : 0.8);
				float fleck = clamp(0.13 + 0.94 * tex.g + 0.30 * grit, 0.0, 1.0);
				EMISSION += vec3(1.0, 0.78, 0.46) * band * polished * fleck * lit
					* smoothstep(0.58, 0.97, dot(reflected, to_sun)) * 0.84;
			}
		}
	}
	if (puddles > 0.0) {
		float outside = (1.0 - UV2.x) * (1.0 - 0.83 * gutter);
		if (hk_route==3) outside *= smoothstep(.51,.985,COLOR.a);
		ROUGHNESS = mix(ROUGHNESS, max(0.64, ROUGHNESS), UV2.x);
		// The travelled line sheds water. Patched dips stay glossy longer than
		// the exposed aggregate between them. Both follow the road in metres.
		float low = texture(dapple, wp.xz * 0.021 + vec2(0.13, 0.71)).r * 0.65 + texture(dapple, wp.xz * 0.006).r * 0.35;
		float cleared = tracks * (raining ? .94 : .61);
		float basin = low + .045*lane + .078*verge - .236*cleared + (tex.g-.23)*.085;
		float water = smoothstep(1.0 - puddles, 1.0 - puddles + 0.13, basin) * (1.0 - max(edge, centre));
		water *= outside;
		// damp rim around each puddle: darker, half-glossy asphalt
		float damp = smoothstep(1.0 - puddles - 0.16, 1.0 - puddles + 0.02, basin) * (1.0 - water) * (1.0 - max(edge, centre));
		damp *= outside;
		ALBEDO = mix(ALBEDO, ALBEDO * 0.83, damp);
		ROUGHNESS = mix(ROUGHNESS, max(0.18, ROUGHNESS * 0.72), damp);
		// Water is a dielectric. Keep the road visible under it even with a dark reflection sky.
		ALBEDO *= 1.0 - 0.36 * water;
		ROUGHNESS = mix(ROUGHNESS, 0.155, water);
		ROUGHNESS = mix(ROUGHNESS, max(0.49,ROUGHNESS), cleared*outside);
		NORMAL_MAP_DEPTH = mix(grain, 0.08, water);
		SPECULAR = mix(0.45, 0.58, water);
		// A broad sky band and broken, narrower lights share the same water mask.
		// No screen copy, extra shadow maps or per-lamp geometry passes on WebGL.
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 eye = CAMERA_POSITION_WORLD - wp;
		vec3 flat_eye = eye - n * dot(n, eye);
		float horizontal = max(length(flat_eye), 0.01);
		vec3 tangent = -flat_eye / horizontal;
		vec3 side = cross(n, tangent);
		float slope = max(0.015, dot(n, eye) / horizontal);
		float wet = outside * (raining ? 0.42 : 0.12) + 0.24 * damp + 0.65 * water;
		float ripple = (NORMAL_MAP.x - 0.5) * 2.4;
		// The coarse grain breaks the edge of a puddle without moving the
		// reflected source or sampling an extra normal map.
		float sparkle = (0.59 + 0.68 * grit) * mix(0.7, 1.14, smoothstep(0.12, 0.58, tex.g));
		if (rain_detail && raining) {
			float drops = texture(dapple, wp.xz * vec2(0.32, 0.57) + TIME * vec2(0.017, -0.023)).r;
			ripple += (drops - 0.5) * 1.05;
			sparkle *= 0.56 + 0.85 * drops;
		}
		float film = wet * sparkle * (1.0 - 0.72 * max(edge, centre)) * (1.0-.50*cleared);
		vec3 mirrored = normalize(tangent + n*max(.01,slope + ripple*.126) + side*ripple*.063);
		vec3 cloud = textureLod(reflection_sky, sky_uv(mirrored, to_sun), 4.5 - 1.89 * water).rgb;
		vec3 sky = sky_radiance(cloud, mirrored, to_sun, twilight);
		float visibility = 1.0;
		vec3 enclosure = vec3(.046,.082,.066);
		if (street_uv.z > 0.0) {
			float datum;
			vec4 district = street_view(wp,mirrored,datum);
			visibility = district.x * (1.0-.76*district.w);
			float evening = night_markings ? 1.0 : twilight;
			float azimuth = max(dot(mirrored, to_sun), 0.0);
			enclosure = street_return(district, wp + mirrored * district.z - vec3(0.,datum,0.), evening, night_markings ? 0.0 : azimuth * azimuth);
		} else if (crown_uv.z > 0.0) {
			visibility = 1.0 - 0.92 * canopy_cover(wp, mirrored, 0.85);
		}
		sky = mix(enclosure,sky,visibility) * (night_markings ? .39 : .84);
		float glaze = mix(graze, 0.18 + 0.82 * graze, water);
		EMISSION += sky * glaze * film;
		// Project the reflected view onto the local street walls. Near the
		// verge the ray sees signs, further in it sees upper floors and sky.
		if (street.x > 0.0 && rain_detail && (night_markings || twilight > 0.0)) {
			vec3 right = normalize((INV_VIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
			float lateral = dot(tangent, right) + ripple * 0.042;
			float along = dot(tangent, cross(n, right));
			float reach = (street.x - sign(lateral) * x) / max(abs(lateral), 0.055);
			float s = UV.y + reach * along + ripple * 1.55;
			if (guide_lap > 0.0) {
				s = mod(s, guide_lap);
			}
			vec4 shop = textureLod(shop_lights, vec2(s * street.y, lateral < 0.0 ? 0.25 : 0.75), 0.0);
			float height = reach * slope + ripple * 2.1;
			float show = shop.a * (1.0 - smoothstep(26.0, 58.0, reach)) * (1.0 - smoothstep(14.0, 24.0, height));
			float band = 1.0 - smoothstep(0.45, 2.9, abs(height - 4.0));
			float panes = smoothstep(0.17, 0.78, fract(s * 0.19)) * (0.58 + 0.42 * grit);
			vec3 windows = mix(vec3(0.22, 0.57, 1.0), vec3(1.0, 0.56, 0.22), shop.r);
			vec3 spill = mix(windows * (0.14 + 0.52 * panes), shop.rgb * 1.18 + 0.065, band);
			EMISSION += spill * show * film * (0.34 + 0.54 * water);
		}
		vec3 shine = vec3(0.0);
		for (int i = 0; i < lamp_count; i++) {
			vec3 delta = lamp_positions[i] - wp;
			float fade = 1.0 - smoothstep(44.0, 66.0, length(lamp_positions[i] - CAMERA_POSITION_WORLD));
			float beam = glint(delta, n, tangent, side, slope, ripple, 0.54, 2.1 + 0.8 * water);
			shine += lamp_colour * fade * (beam * 1.65 + 0.09 / (1.0 + dot(delta, delta) * 0.024));
		}
		if (horizontal < 14.0) {
			float rear = glint(tail_left - wp, n, tangent, side, slope, ripple, 0.23, 0.47)
				+ glint(tail_right - wp, n, tangent, side, slope, ripple, 0.23, 0.47);
			shine += vec3(1.0, 0.018, 0.008) * rear * (braking ? 1.85 : 0.76);
		}
		// A real pair of rear lights, using the same wet film as our own.
		// Bound their influence so the opposite leg of a hairpin stays dark.
		if (traffic_left.w > 0.0 && rain_detail && raining) {
			vec3 d = traffic_left.xyz - wp;
			float r2 = dot(d, d);
			if (r2 < 144.0) {
				float red = glint(d, n, tangent, side, slope, ripple, 0.25, 0.51)
					+ glint(traffic_right - wp, n, tangent, side, slope, ripple, 0.25, 0.51);
				shine += vec3(1.0, 0.027, 0.009) * red * traffic_left.w * (1.0 - smoothstep(36.0, 144.0, r2));
			}
		}
		EMISSION += shine * film;
	}
	// Dry concrete under cover. The broad sheen follows the paired ceiling
	// lamps, never the rain or the exterior sky. Keep paint and guidance clear.
	if (UV2.x > 0.0) {
		float rows = 1.0 - smoothstep(0.14, 1.65, abs(abs(x) - 1.8));
		float metres = hk_route == 1 ? forward_s - harbour_span.x : UV2.y;
		if (hk_route == 3) metres = forward_s-c1_lamp_origin(forward_s);
		float pool = mix(tube_spill(metres), 0.62, smoothstep(0.08, 0.24, end_aa));
		float stone = 0.26 + 0.67 * tex.g + 0.32 * grit;
		vec3 wash = TUBE_WARM * (0.035 + 0.24 * pool * (0.35 + 0.65 * rows));
		wash += TUBE_COOL * (0.05 + 0.21 * verge);
		if (hk_route==3) {
			// A closed vault blocks the directional source at grazing
			// angles too. Its actual wall lamps graze the shoulders.
			SPECULAR *= 1.-UV2.x;
			ROUGHNESS = mix(ROUGHNESS,.88,UV2.x);
			ALBEDO *= mix(vec3(1.),vec3(.34,.36,.38),UV2.x);
			float flank = smoothstep(.38,1.,abs(x)/max(1.,UV2.y));
			float bar = c1_zone(forward_s,3972.,4460.,8.)*
				hk_line(mod(forward_s,26.)-13.,.29,max(.01,end_aa));
			ALBEDO *= mix(vec3(1.),vec3(1.23,.585,.452),bar);
			stone = .59+.48*tex.g+.17*grit;
			wash = vec3(.78,.831,.86)*(.223+.121*pool*(.33+.67*flank));
			wash *= mix(vec3(1.),vec3(1.265,.41,.28),bar);
			EMISSION += vec3(.52,.556,.571)*max(edge,centre)*UV2.x;
		} else if (hk_route==1) {
			// No direct sun under the fixed deck. Two continuous rows of
			// warm-white tubes and inlaid amber lamps closer to the walls.
			ALBEDO *= mix(vec3(1.),vec3(.294,.265,.234),UV2.x);
			SPECULAR *= 1.-UV2.x;
			ROUGHNESS = mix(ROUGHNESS,.89,UV2.x);
			stone = .62+.39*tex.g+.124*grit;
			wash = salisbury_deck(x,salisbury_pool(metres,end_aa*18.),
					salisbury_apron(metres,night_markings,twilight));
			wash *= salisbury_adaptation(CAMERA_POSITION_WORLD.xz,night_markings,twilight);
			EMISSION += vec3(.506,.453,.365)*max(edge,centre)*UV2.x;
		}
		EMISSION += wash * stone * UV2.x * (1.0 - 0.75 * max(edge, centre));
	}
	// Cut the shader's unshadowed direct highlight in the same place.
	SPECULAR *= 1.0 - min(0.93, 2.25 * shade_amount);
	if (golden_hour && solid_wall) {
		// Preserve enough headroom for the broken centre paint in the canyon.
		SPECULAR *= 0.38;
		ROUGHNESS = max(ROUGHNESS, 0.41);
	}
	ROUGHNESS = mix(ROUGHNESS, max(ROUGHNESS, 0.78), blocked * (1.0 - UV2.x));
	// World-anchored chevrons use the road's own depth, slopes and surface.
	// No extra draw pass, texture reads or scrolling geometry.
	if (guide.w > 0.0 && line_sample.y > 0.0) {
		float ahead = UV.y - guide.x;
		if (guide_lap > 0.0 && ahead < -0.5 * guide_lap) {
			ahead += guide_lap;
		}
		float lateral = abs(x - line_sample.x);
		if (ahead > 0.0 && ahead < guide.y && lateral < 1.0) {
			float phase = abs(fract((UV.y + lateral * 1.55) / 5.0 + 0.5) - 0.5) * 5.0;
			float blur = clamp(end_aa * 18.0 + aa, 0.08, 0.78);
			float mark = (1.0 - smoothstep(0.50 - blur, 0.50 + blur, phase))
				* (1.0 - smoothstep(0.65 - aa, 0.65 + aa, lateral));
			float fade = smoothstep(3.0, 9.0, ahead) * smoothstep(0.0, 17.0, guide.y - ahead);
			float intensity = 0.82 * mark * fade * guide.w * line_sample.y;
			vec3 ink = mix(vec3(0.025, 0.90, 0.68), vec3(1.0, 0.56, 0.04), smoothstep(0.0, 0.5, guide.z));
			ink = mix(ink, vec3(1.0, 0.065, 0.025), smoothstep(0.5, 1.0, guide.z));
			ALBEDO = mix(ALBEDO, ink, intensity);
			EMISSION = mix(EMISSION, ink * 0.76, intensity);
		}
	}
}
