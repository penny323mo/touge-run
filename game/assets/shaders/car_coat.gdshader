shader_type spatial;
// Clear coat over car paint and glass: a second, additive pass that mirrors the sky with a Fresnel
// falloff (faint face-on, strong at glancing angles). This is what makes paint read as lacquer
// rather than plastic; the base pass underneath keeps the colour and the sun's highlight.
render_mode blend_add, unshaded, depth_draw_never, cull_back, fog_disabled;

uniform sampler2D sky : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D crown : filter_linear_mipmap, repeat_disable;
uniform sampler2D crown_map : filter_linear_mipmap, repeat_disable;
uniform vec3 crown_uv = vec3(0.0);  // world XZ origin, then inverse size in metres
uniform float canopy = 0.0;
uniform float open_sky = 1.0;
#include "horizon.gdshaderinc"
#include "tunnel_light.gdshaderinc"
uniform vec4 road_anchor = vec4(0.0); // centreline XYZ and metres along the street or tunnel
uniform vec2 road_right = vec2(1.0, 0.0);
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
		vec3 sweep = vec3(bend, 0.0, (panel.z + 1.05) * 0.15);
		n = normalize(n + mat3(MODEL_MATRIX) * sweep * pane);
	}
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	vec3 r = reflect(-v, n);
	vec2 uv = vec2(atan(r.x, -r.z) / TAU + 0.5, acos(clamp(r.y, -1.0, 1.0)) / PI);
	vec3 env = pow(textureLod(sky, uv, blur).rgb, vec3(contrast));
	// Approximate the roadside with the same crown silhouette as the scenery. Parallax
	// comes from world position, so it stops when parked. Mips soften the leaves on paint.
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float azimuth = uv.x * 10.0 + dot(world.xz, vec2(0.046, 0.061));
	float rim = smoothstep(0.015, 0.19, r.y);
	if (canopy > 0.0) {
		vec2 card = vec2(fract(azimuth), clamp(0.79 - r.y * 0.92, 0.0, 1.0));
		float leaves = textureLod(crown, card, 3.4 + blur).a;
		float cover = canopy;
		if (crown_uv.z > 0.0) {
			// Project the ray onto the average crown height. An opening now
			// reveals the sky even on a densely wooded course.
			vec2 hit = world.xz + r.xz * (8.5 / max(r.y, 0.24));
			cover = textureLod(crown_map, (hit - crown_uv.xy) * crown_uv.z, blur * 0.32).r;
			cover = mix(canopy * 0.25, 1.0, smoothstep(0.03, 0.86, cover));
		}
		rim *= 1.0 - cover * (0.12 + 0.88 * smoothstep(0.05, 0.78, leaves));
	} else {
		// City blocks cut a harder skyline than trees.
		float roof = 0.22 + 0.18 * cos(floor(azimuth) * 2.51327);
		rim *= smoothstep(roof, roof + 0.08, r.y);
	}
	if (twilight > 0.0 || energy < 0.6) {
		env = horizon_light(env, r, to_sun, twilight);
	}
	// A bright sky and a darker treeline separate the curved shoulders from
	// the side panels, without lifting the diffuse colour in the shade.
	env = mix(surround * 0.5, env * (1.0 + 0.22 * rim), rim);
	env = mix(ground_col, env, smoothstep(-0.16, -0.015, r.y));
	float fres = f0 + (1.0 - f0) * pow(1.0 - ndv, 3.5);
	// The same skyline mask cuts the reflected office lights off at the roof.
	// Filter in angle space so window rows soften across curved body panels.
	vec3 urban = vec3(0.0);
	if (canopy <= 0.0 && (energy < 0.6 || twilight > 0.0)) {
		vec2 cell = vec2(azimuth * 5.0, r.y * 14.0);
		vec2 pane = abs(fract(cell) - 0.5);
		vec2 bars = 1.0 - smoothstep(vec2(0.18), vec2(0.43), pane);
		float lit = smoothstep(0.4, 0.64, fract(dot(floor(cell), vec2(0.37, 0.73))));
		float mask = (1.0 - rim) * smoothstep(0.0, 0.14, r.y);
		float windows = mix(bars.x * bars.y * lit, 0.16, smoothstep(0.18, 0.75, length(fwidth(cell))));
		vec3 office = mix(vec3(0.39, 0.63, 1.0), vec3(1.0, 0.58, 0.24), lit);
		urban = mask * (vec3(0.06, 0.1, 0.21) + office * 0.8 * windows);
	}
	// The shaded base material already gets the sun and lamps. An extra unshadowed
	// highlight here used to shine straight through trees and tunnel ceilings.
	// At low light the upper glass still catches a narrow, cool sky reflection.
	float skylight = rim * (1.0 - smoothstep(0.34, 0.78, energy));
	// A soft strip of open sky at the shoulder of each panel, cut by the skyline.
	float belt = (1.0 - smoothstep(0.04, 0.26, abs(r.y - 0.32))) * rim;
	vec3 edge = mix(vec3(0.23, 0.39, 0.7), vec3(1.0, 0.51, 0.24), twilight * max(dot(r, to_sun), 0.0));
	vec3 radiance = (env * energy + urban + vec3(0.09, 0.17, 0.32) * skylight + belt * edge * 0.46) * fres * strength;
	// Diffuse skylight returned by the lacquer's coloured base. Keep it
	// on upright, shaded panels; glass and dark trim carry no pigment.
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
		radiance += urban * (0.52 + 0.46 * grazing);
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
			// Above the fascia, the same street projection picks up lit
			// upper floors. Average unresolved windows on curved panels.
			vec2 grid = vec2(along / 3.2, (h - 4.4) / 3.2);
			vec2 pane = abs(fract(grid) - 0.5);
			float window = (1.0 - smoothstep(0.18, 0.36, pane.x)) * (1.0 - smoothstep(0.16, 0.32, pane.y));
			window = mix(window, 0.25, smoothstep(0.2, 0.85, length(fwidth(grid))));
			float floors = smoothstep(4.4, 6.0, h) * (1.0 - smoothstep(13.0, 24.0, h));
			vec3 office = mix(vec3(0.18, 0.32, 0.6), vec3(0.76, 0.48, 0.23), shop.r);
			vec3 spill = neon * sign_band + vec3(0.28, 0.34, 0.45) * display + office * window * floors;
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
			indoor *= (0.19 + 0.76 * fres + 0.32 * pane) * strength;
			indoor += pigment * (0.12 + 0.11 * pool) * upright + flake * (0.32 + 0.32 * pool);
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
