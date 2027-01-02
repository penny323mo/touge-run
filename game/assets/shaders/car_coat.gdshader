shader_type spatial;
// Clear coat over car paint and glass: a second, additive pass that mirrors the sky with a Fresnel
// falloff (faint face-on, strong at glancing angles). This is what makes paint read as lacquer
// rather than plastic; the base pass underneath keeps the colour and the sun's highlight.
render_mode blend_add, unshaded, depth_draw_never, cull_back, fog_disabled;

uniform sampler2D sky : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D crown : filter_linear_mipmap, repeat_disable;
#include "canopy_reflection.gdshaderinc"
uniform float canopy = 0.0;
uniform bool conifer = false;
uniform float open_sky = 1.0;
uniform float sun_cover = 0.0;
#include "horizon.gdshaderinc"
#include "street_profile.gdshaderinc"
#include "guia_reflection.gdshaderinc"
#include "tunnel_light.gdshaderinc"
#include "salisbury.gdshaderinc"
uniform vec4 road_anchor = vec4(0.0); // centreline XYZ and metres along the street or tunnel
uniform vec2 road_right = vec2(1.0, 0.0);
uniform bool harbour_tube = false;
uniform float tunnel_side = 0.;
uniform sampler2D shop_lights : filter_linear, repeat_disable;
uniform vec2 street = vec2(0.0);
uniform float twilight = 0.0;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform float energy = 1.0;      // sky brightness of the scene (night skies reflect almost nothing)
uniform float strength = 1.0;
uniform float f0 = 0.06;         // reflection looking straight at the surface
uniform float contrast = 1.32;
uniform vec3 surround : source_color = vec3(0.12, 0.16, 0.1);
uniform vec3 ground_col : source_color = vec3(0.05, 0.05, 0.055);
// WetLighting supplies the same nearby lamp heads to asphalt and clear coat.
uniform vec3 lamp_positions[8];
uniform int lamp_count = 0;
uniform vec3 lamp_colour = vec3(1.0);
// Only the GT's merged mesh shares a known glass profile. The other
// vehicles retain their own panel normals, dimensions and lamp positions.
uniform bool gt_glass = false;
uniform bool stop_light = false;
uniform bool gt_paint = false;
uniform bool body_finish = false;
uniform bool laminated = false;
varying vec3 panel;
uniform float blur = 1.0;
uniform vec3 pigment : source_color = vec3(0.0);

// Salisbury Road. Survey elevations in metres above Principal Datum.
// Four knots keep the deck and its derivative continuous on both ramps.
// Fit reproduced from the 130 sections by tools/hk/harbour/test_portal.py.
const vec4 SOFFIT_KNOTS = vec4(-.6,-.2,.2,.6);
const vec3 SOFFIT_BASE = vec3(-.647075,-.733851,1.735375);
const vec4 SOFFIT_CURVE = vec4(.753277,.309979,-.353401,2.893675);

vec2 soffit_plane(float station) {
	float x = (clamp(station,0.,128.5)-64.)/64.;
	vec4 d = max(vec4(x)-SOFFIT_KNOTS,vec4(0.));
	float h = SOFFIT_BASE.x+x*(SOFFIT_BASE.y+x*SOFFIT_BASE.z)+dot(d*d,SOFFIT_CURVE);
	float slope = (SOFFIT_BASE.y+2.*(SOFFIT_BASE.z*x+dot(d,SOFFIT_CURVE)))/64.;
	return vec2(h,slope);
}

vec2 soffit_intersections(float s, float y, float ds, float rise) {
	// Project to the local tangent first. At that hit, correct for
	// curvature and the two different drops below the concrete deck.
	vec2 start = soffit_plane(s);
	float t = (start.x-y-.136)/max(.08,rise-ds*start.y);
	vec2 hit = soffit_plane(s+t*ds);
	return vec2(t)+(vec2(hit.x-y-t*rise)-vec2(.136,.083))/max(.08,rise-ds*hit.y);
}

void vertex() {
	panel = VERTEX;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	// The GT window is almost planar. Account for the wrap towards the
	// pillars so the centre sees sky but the edges pick up the passing trees.
	float pane = 0.0;
	if (gt_glass) {
		pane = smoothstep(0.28, 0.56, -panel.z) * smoothstep(0.72, 0.93, n.y);
		float bend = panel.x * (0.14 + 0.64 * panel.x * panel.x);
		// The glass rolls into the pillars more sharply than the centre.
		// With a local survey those outer normals can reflect the side
		// walls and lamps behind the car instead of a second flat horizon.
		float slope = (panel.z + 1.05) * 0.15;
		if (guia_pitch != 0. || (tunnel_side > .01 && open_sky < 1.)) {
			bend = panel.x * (.32 + .96 * panel.x * panel.x);
			slope = (panel.z + 1.05) * .20 - .048;
		}
		vec3 sweep = vec3(bend, 0.0, slope);
		n = normalize(n + mat3(MODEL_MATRIX) * sweep * pane);
	}
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	vec3 r = reflect(-v, n);
	vec2 uv = sky_uv(r, to_sun);
	vec3 env = sky_radiance(textureLod(sky, uv, blur).rgb, r, to_sun, twilight);
	env = pow(max(env, vec3(0.0)), vec3(contrast));
	// The roof opening, sun and passing trees belong to the world.
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float rim = smoothstep(0.005, 0.15, r.y);
	vec3 below = surround * 0.50;
	vec3 urban = vec3(0.0);
	vec3 bounce_side = vec3(0.);
	if (guia_pitch != 0.) {
		vec4 facade = guia_return(world,r,road_anchor,road_right);
		float night = 1.-smoothstep(.34,.72,energy);
		float footprint = length(fwidth(r));
		if (c1_chainage<0.) facade = guia_soffit(facade,world,r,night,footprint);
		if (guia_gate.w > 0.) {
			facade = guia_banner(facade,world,r,night,footprint);
		}
		float horizon = smoothstep(-.12,.035,r.y);
		// RGB already includes the visible fraction of this building.
		// Unweight only for the environment mix. Alpha hides the actual
		// sky under a span as well as along the building silhouettes.
		vec3 face = facade.rgb/max(.075,facade.a);
		below = mix(below,face,smoothstep(.0,.14,facade.a));
		rim *= 1.-facade.a;
		urban = facade.rgb*horizon*mix(.49,1.15,night);
		// Painted shoulders also return diffuse light from the wall
		// facing the panel. Sample in the frame of the road, never the
		// camera, so reversing the route preserves the source of light.
		if (gt_paint || body_finish || gt_glass || laminated) {
			float side = dot(n.xz,road_right);
			float roll = smoothstep(.05,.48,abs(side))*smoothstep(-.12,.35,n.y);
			vec2 facing = sign(side)*road_right;
			vec3 aim = vec3(facing.x,.32+.19*max(0.,n.y),facing.y);
			vec4 spill = guia_return(world,normalize(aim),road_anchor,road_right);
			float surface = gt_glass || laminated ? .34 : .52;
			bounce_side = spill.rgb*roll*surface*(.21+.79*night);
		}
	} else if (street_uv.z > 0.0) {
		float datum;
		vec4 district = street_view(world,r,datum);
		vec3 hit = world + r * district.z;
		hit.y -= datum;
		float night = 1.0 - smoothstep(0.34, 0.72, energy);
		float evening = max(twilight, night);
		float sunward = max(dot(r, to_sun), 0.0);
		below = street_return(district, hit, evening, sunward * sunward * (1.0 - night));
		rim *= district.x * (1.0 - 0.88 * district.w);
		float wall = (1.0 - district.x) * smoothstep(-0.025, 0.12, r.y);
		// A dark window reflects the broad street silhouette, not a
		// luminous wall with a hard skyline at night.
		urban = below * wall * (street_relief ? .41-.09*night : .35+.55*night);
	} else if (canopy > 0.0) {
		if (crown_uv.z > 0.0) {
			float cover = canopy_cover(world, r, blur * 0.36);
			// The coarse survey gives the opening, while its own branch
			// texture breaks the edge. Mirror the central leafy part of
			// the atlas in world metres to avoid a cut at each repetition.
			vec2 hit = world.xz + r.xz * (8.4 / max(r.y, 0.23));
			vec2 folded = abs(fract(mat2(vec2(0.038, 0.057), vec2(-0.057, 0.038)) * hit) * 2.0 - 1.0);
			vec2 leaf_uv = vec2((conifer ? 0.089 : 0.456) + folded.x * 0.196, 0.19 + folded.y * 0.63);
			float leaf = textureLod(crown, leaf_uv, 1.92 + 0.92 * blur + 1.58 * (1.0 - clamp(r.y, 0.0, 1.0))).a;
			float growth = smoothstep(conifer ? 0.24 : 0.15, conifer ? 0.73 : 0.61, leaf);
			float silhouette = smoothstep(0.05, 0.95, cover * (0.49 + 0.86 * growth));
			rim *= 1.0 - 0.96 * silhouette;
			below *= 0.60 + 0.72 * (1.0 - silhouette);
		} else {
			// The procedural rally road and the showroom have no survey.
			float azimuth = uv.x * 10.0 + dot(world.xz, vec2(0.046, 0.061));
			vec2 card = vec2(fract(azimuth), clamp(0.79 - r.y * 0.92, 0.0, 1.0));
			float leaves = textureLod(crown, card, 3.4 + blur).a;
			rim *= 1.0 - canopy * smoothstep(0.05, 0.78, leaves);
		}
	}
	env = mix(below, env * (1.0 + 0.16 * rim), rim);
	env = mix(ground_col, env, smoothstep(-0.16, -0.015, r.y));
	float fres = f0 + (1.0 - f0) * pow(1.0 - ndv, 3.5);
	// The shaded base material already gets the sun and lamps. An extra unshadowed
	// highlight here used to shine straight through trees and tunnel ceilings.
	// At low light the upper glass still catches a narrow, cool sky reflection.
	float skylight = rim * (1.0 - smoothstep(0.34, 0.78, energy));
	// A soft strip of open sky at the shoulder of each panel, cut by the skyline.
	float belt = (1.0 - smoothstep(0.04, 0.26, abs(r.y - 0.32))) * rim;
	vec3 edge = mix(vec3(0.23, 0.39, 0.7), vec3(1.0, 0.51, 0.24), twilight * max(dot(r, to_sun), 0.0));
	// Preserve the blue sky in shadow while the warm shoulder fades.
	edge *= 1.0 - sun_cover * vec3(0.56, 0.39, 0.16);
	vec3 radiance = (env * energy + urban + vec3(0.09, 0.17, 0.32) * skylight + belt * edge * 0.46) * fres * strength;
	// Diffuse skylight returned by the lacquer's coloured base. Keep it
	// on upright, shaded panels; glass and dark trim carry no pigment.
	radiance += bounce_side;
	float upright = 1.0 - smoothstep(0.18, 0.84, abs(n.y));
	float bounce = 0.05 + 0.15 * twilight + 0.12 * (1.0 - smoothstep(0.34, 0.78, energy));
	float shade = 1.0 - smoothstep(0.0, 0.65, dot(n, to_sun));
	// A broad, tinted return from the metallic base under the clear sky
	// highlight. Its angle follows the actual panel normal, not screen UV.
	// Smooth the horizon across subpixel bevels instead of adding flake noise.
	float width = clamp(fwidth(r.y), 0.025, 0.23);
	float shoulder = 1.0 - smoothstep(0.035, 0.33 + width, abs(r.y - 0.065));
	float sky_fill = smoothstep(-0.42, 0.38, n.y);
	float face = (1.0 - fres) * upright;
	vec3 flake = pigment * face * sky_fill * (0.125 + 0.34 * shoulder);
	radiance += pigment * face * shade * bounce + flake * (0.38 + 0.62 * energy);
	// The blue upper sky and a warmer broken skyline roll over the glass
	// and the painted haunches. Reference the environment in world space,
	// including gaps between crowns, rather than drawing a screen highlight.
	if (gt_glass) {
		float rim_light = smoothstep(0.15, 0.9, rim);
		float grazing = 1.0 - smoothstep(0.4, 0.91, ndv);
		vec3 zenith = mix(vec3(0.12, 0.27, 0.51), vec3(0.21, 0.17, 0.39), twilight);
		vec3 cool = env * (0.42 + 0.52 * grazing) + zenith * (0.2 + 0.44 * grazing);
		float sky_top = 1.0 - smoothstep(0.55, 1.57, -panel.z);
		float wrap = 1.0 - 0.48 * smoothstep(0.33, 0.68, abs(panel.x));
		radiance += cool * energy * rim_light * mix(0.53, (0.17 + 0.64 * sky_top) * wrap, pane);
		float return_gain = guia_pitch != 0. ? .64+.6*grazing : .52+.46*grazing;
		radiance += urban * return_gain;
	}
	if (gt_paint) {
		float lip = 1.0 - smoothstep(0.01, 0.18 + width, abs(r.y - 0.18));
		float diffuse = 0.28 + 0.72 * smoothstep(-0.25, 0.65, n.y);
		float roll = smoothstep(0.12, 0.92, n.y);
		// The undercut sees tarmac instead of the open sky. Only the
		// raised lip picks up the horizon return at the bottom of the bumper.
		float lower = 1.0 - smoothstep(0.39, 0.72, panel.y);
		float lip_return = 1.0 - smoothstep(0.012, 0.09, abs(panel.y - 0.51));
		radiance *= 1.0 - 0.36 * lower;
		radiance += vec3(0.11, 0.08, 0.07) * face * lip_return * energy;
		vec3 tint = mix(vec3(0.53, 0.72, 1.0), vec3(1.0, 0.57, 0.33), twilight);
		radiance += (0.075 * roll + 0.17 * lip) * env * tint * energy;
		radiance += pigment * (0.21 * diffuse + 0.38 * lip * face) * (0.48 + 0.52 * energy);
		// Bounce from the road reaches the aft panel between the
		// spoiler and diffuser. Grazing normals pick up a neutral return
		// through the clear layer, while the red or blue base stays visible.
		float shoulder_line = smoothstep(-.4,.28,n.y) * (1.0-smoothstep(.31,.73,n.y));
		float sheet = smoothstep(.38,.62,panel.y) * (1.0-smoothstep(.98,1.19,panel.y));
		float fill = (.23+.77*energy)*(.64+.36*shade)*(.98-.48*sun_cover);
		float sweep = 1.0-smoothstep(.0,.24+width,abs(r.y+.22));
		radiance += pigment*sheet*face*fill*(.115+.19*shoulder_line+.21*sweep);
		radiance += vec3(.064,.067,.073)*sheet*fill*(.18+.82*sweep)*upright;
	}
	// The coachbuilt panels have their own geometry. Use the actual
	// horizon for long highlights and cool the glass at glancing angles.
	// There is no fixed-height bright stripe around the number plate.
	if (laminated) {
		vec3 sky_tint = mix(vec3(0.12, 0.235, 0.43), vec3(0.29, 0.17, 0.24), twilight);
		float angle = 1.0 - smoothstep(0.14, 0.93, ndv);
		radiance += (env * 0.53 + sky_tint * 0.29) * rim * energy * (0.41 + 0.45 * angle);
		radiance += urban * (0.32 + 0.33 * angle);
	}
	if (body_finish) {
		float sky_edge = 1.0 - smoothstep(0.028, 0.216 + width, abs(r.y - 0.14));
		float reflectivity = 0.22 + 0.43 * smoothstep(0.05, 0.92, n.y);
		vec3 light = mix(vec3(0.59, 0.76, 1.0), vec3(1.0, 0.62, 0.33), twilight);
		radiance += env * light * (0.075 + 0.19 * sky_edge) * energy * reflectivity;
		radiance += pigment * (0.19 * reflectivity + 0.16 * sky_edge * face) * (0.4 + 0.6 * energy);
	}
	// Moving lamp highlights track the real head positions across glass and paint.
	for (int i = 0; i < lamp_count; i++) {
		vec3 delta = lamp_positions[i] - world;
		float distance_sq = max(dot(delta, delta), 0.01);
		float miss = max(0.0, 1.0 - dot(r, delta * inversesqrt(distance_sq)));
		float lobe = 1.0 / (1.0 + 115.0 * miss);
		float attenuation = 1.0 - smoothstep(64.0, 400.0, distance_sq);
		radiance += lamp_colour * (lobe * lobe + 0.09 * lobe) * attenuation * (0.4 + fres) * strength;
	}
	if (street.x > 0.0 || open_sky < 1.0) {
		// Project the reflected ray in track coordinates. Car yaw, banking and
		// camera orbit change the reflection, never the location of a light.
		vec3 local = world - road_anchor.xyz;
		vec2 forward = vec2(road_right.y, -road_right.x);
		float x = dot(local.xz, road_right);
		float s = road_anchor.w + dot(local.xz, forward);
		float dx = dot(r.xz, road_right);
		float ds = dot(r.xz, forward);
		if (street.x > 0.0) {
			float t = (street.x - sign(dx) * x) / max(abs(dx), 0.12);
			float h = local.y + t * r.y;
			float along = s + t * ds;
			vec4 shop = textureLod(shop_lights, vec2(along * street.y, dx < 0.0 ? 0.25 : 0.75), 0.0);
			float visible = shop.a * (1.0 - smoothstep(16.0, 32.0, t));
			float sign_band = 1.0 - smoothstep(0.4, 1.6 + 0.4 * blur, abs(h - 3.95));
			float display = 1.0 - smoothstep(0.65, 1.75, abs(h - 1.4));
			vec3 neon = shop.rgb * 1.65 + vec3(0.12, 0.15, 0.22);
			vec3 spill = neon * sign_band + vec3(0.28, 0.34, 0.45) * display;
			radiance += spill * visible * (0.24 + 0.78 * fres) * strength;
			// Diffuse light reaches a door even when its mirror direction
			// points at the road. Only the shop facing this panel contributes.
			float facing = dot(n.xz, road_right);
			vec4 adjacent = textureLod(shop_lights, vec2(s * street.y, facing < 0.0 ? 0.25 : 0.75), 0.0);
			float door = facing * facing * smoothstep(0.12, 0.75, local.y);
			vec3 fill = pigment * (0.21 + 0.32 * adjacent.rgb) + vec3(0.022, 0.033, 0.063);
			radiance += door * fill * (0.48 + 0.52 * adjacent.a);
			// A soft coloured highlight follows the sign on the curved wing.
			radiance += adjacent.rgb * pigment * door * shoulder * adjacent.a * 0.52;
		}
		if (open_sky < 1.0) {
			float t = (5.2 - local.y) / max(r.y, 0.12);
			float cross_m = abs(abs(x + t * dx) - 1.8);
			float footprint = 1.0 - smoothstep(0.12, 0.54 + 0.21 * blur, cross_m);
			float strip = footprint * tube_strip(s + t * ds) * smoothstep(0.13, 0.44, r.y);
			float side = 1.0 - smoothstep(0.03, 0.25, abs(r.y - 0.05));
			float pool = tube_spill(s);
			// The broad pool on the vault remains visible between the
			// sharper fittings, especially in the dark rear glass.
			float vault = smoothstep(0.08, 0.65, r.y);
			vec3 indoor = TUBE_WARM * (0.095 * pool + strip * 1.35 + 0.32 * vault * tube_spill(s + t * ds));
			indoor += TUBE_COOL * (0.10 + 0.42 * side);
			if (tunnel_side > .01) {
				// Intersect the reflected ray with the wall-mounted fittings.
				// Their 12 m spacing and 2 m origin stay fixed in reverse.
				float wall_t = (tunnel_side-sign(dx)*x)/max(abs(dx),.10);
				float wall_h = local.y+wall_t*r.y;
				float along = s+wall_t*ds;
				float optic = 1.-smoothstep(.13,.52+blur*.15,abs(wall_h-4.87));
				float unit = 1.-smoothstep(.58,1.02,abs(mod(along+4.,12.)-6.));
				float liner = smoothstep(.3,2.1,wall_h)*(1.-smoothstep(3.8,5.9,wall_h));
				float lintel_t = (5.6-local.y)/max(.12,r.y);
				float cross_x = abs(x+lintel_t*dx);
				float under = (1.-smoothstep(tunnel_side-.32,tunnel_side+.32,cross_x))*vault;
				float conduit = smoothstep(.046,.19,abs(cross_x-2.38));
				float vault_lamp = tube_spill(s+lintel_t*ds);
				float scatter = 1.-smoothstep(.15,1.74,abs(wall_h-4.72));
				indoor = vec3(.176,.204,.232)*(.87+.59*pool);
				indoor += vec3(.765,.878,1.)*(.55*liner*tube_spill(along)+optic*unit*2.56);
				indoor += vec3(.658,.773,.946)*scatter*(.14+.58*tube_spill(along));
				indoor += vec3(.37,.42,.49)*under*(.41+.89*vault_lamp)*(.24+.76*conduit);
			} else if (harbour_tube) {
				// The main rail follows the centre of the carriageway.
				// Limit all reflected fittings to the physical roof span.
				vec2 hit = soffit_intersections(s,world.y,ds,r.y);
				float u = s+hit.x*ds;
				float warm_u = s+hit.y*ds;
				float axial = 1.-smoothstep(.132,.47+.16*blur,abs(x+hit.x*dx));
				float fixture = salisbury_cover(u)*vault;
				float bay = abs(mod(u-.07,2.)-1.);
				float bar = 1.-smoothstep(.79,1.,bay);
				float warmth = 1.-smoothstep(.22,.91,abs(mod(warm_u+4.,12.)-6.));
				float flank = 1.-smoothstep(.09,.43+.16*blur,abs(abs(x+hit.y*dx)-2.87));
				float amber = salisbury_cover(warm_u)*vault*warmth*flank;
				indoor = TUBE_WARM*(.16*pool+.22*fixture*tube_spill(u)+1.34*amber);
				indoor += vec3(.98,.94,.87)*(bar*axial*1.87*fixture+.36*side+.105);
				// Same sky split as the running lights. Night is exactly .34.
				indoor += salisbury_apron(s,energy<.5,twilight)*(.61+.47*side);
			}
			indoor *= (0.19 + 0.76 * fres + 0.32 * pane) * strength;
			indoor += pigment * (0.12 + 0.11 * pool) * upright + flake * (0.32 + 0.32 * pool);
			if (tunnel_side > .01) {
				// The lamps remain on even in the daytime. Keep broad
				// indirect light on the boot when the sun is behind it.
				indoor += pigment*(.45+.24*pool)*(.52+.48*upright);
				indoor += vec3(.092,.104,.132)*(.48+.52*pool)*shoulder;
			}
			radiance = mix(indoor, radiance, open_sky);
		}
	}
	if (gt_glass) {
		// Thin laminated heater wires, filtered out when unresolved. The
		// high stop lamp sits inside the lower edge of this specific pane.
		float z = -panel.z;
		float line = z * 7.8;
		float feather = max(0.005, fwidth(line));
		float wire = 1.0 - smoothstep(0.0, 0.04 + feather, abs(fract(line) - 0.5));
		radiance *= 1.0 - 0.12 * pane * wire * (1.0 - smoothstep(0.17, 0.48, feather));
		if (stop_light) {
			float lens = (1.0 - smoothstep(0.19, 0.21, abs(panel.x))) * (1.0 - smoothstep(0.022, 0.044, abs(z - 1.52)));
			radiance += vec3(3.5, 0.085, 0.025) * lens * pane;
		}
	}
	if (body_finish) {
		// Small cavities are protected from unoccluded reflections too.
		// Vertex colour on this surface stores baked short-range visibility.
		radiance *= clamp(COLOR.r, 0.0, 1.0) * mix(0.34, 1.0, smoothstep(0.21, 0.79, panel.y));
	}
	ALBEDO = radiance / (vec3(1.0) + 1.4 * radiance);
}
