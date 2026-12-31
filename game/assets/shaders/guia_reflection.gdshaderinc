// The full circuit is tiled in physical forward order, independent of
// which way a car is travelling. One tile is the upper hemisphere of a
// world-space sample, without a longitude seam at the rear of the car.
uniform sampler2D guia_domes : filter_linear, repeat_disable;
uniform float guia_grade = 0.;
uniform vec2 dome_grid = vec2(48.,32.);
uniform float c1_chainage = -1.;
uniform float guia_pitch = 0.;  // signed metres between centres

vec4 guia_probe(float id, vec3 beam) {
	vec2 tile = vec2(mod(id,dome_grid.x),floor(mod(id,dome_grid.x*dome_grid.y)/dome_grid.x));
	vec2 slope = beam.xz / max(.001,abs(beam.x)+max(0.,beam.y)+abs(beam.z));
	vec2 uv = vec2(slope.x+slope.y,slope.x-slope.y)*.5+.5;
	// Keep both neighbours of the bilinear sample inside this tile.
	vec2 size = dome_grid;
	vec2 half_pixel = .5*size/vec2(textureSize(guia_domes,0));
	return textureLod(guia_domes,(tile+clamp(uv,half_pixel,vec2(1.)-half_pixel))/size,0.);
}

vec4 guia_return(vec3 world, vec3 ray, vec4 anchor, vec2 right) {
	vec2 forward = vec2(right.y,-right.x);
	vec3 delta = world-anchor.xyz;
	float along = dot(delta.xz,forward);
	// Lighting in a C1 tube uses distance from its physical portal.
	// The geometric capture always uses absolute survey chainage.
	float metres = c1_chainage>=0. ? c1_chainage : anchor.w;
	float index = (metres+along)/guia_pitch;
	float blend = fract(index);
	vec2 across = delta.xz-forward*along;
	// A shallow ray usually sees a facade across the street. Steep
	// rays see the nearer flyover. Reproject both dome lookups for
	// the car's lateral position and for the separation of the probes.
	// Estimate the intersection with a deck 4.4 m above the
	// probes. Only steep directions use this plane. Keep the lateral
	// parallax of a distant facade on the horizon.
	float overhead = 4.4 / max(.22,ray.y);
	float distance_m = mix(30.,overhead,smoothstep(.29,.62,ray.y));
	vec3 beam = ray*distance_m;
	// The two capture positions sit at different elevations on a grade.
	beam.y += delta.y-1.38-(along-blend*guia_pitch)*guia_grade;
	beam.xz += across+forward*(blend*guia_pitch);
	vec4 a = guia_probe(floor(index),beam);
	beam.xz -= forward*guia_pitch;
	beam.y -= guia_pitch*guia_grade;
	vec4 b = guia_probe(floor(index)+1.,beam);
	return mix(a,b,blend);
}

uniform vec4 guia_crossings;
uniform vec4 guia_span;

// At the two NAPE flyovers, an angular texel spans more than the width
// of a luminaire. Intersect the same flat central sections that are
// constructed by avenue.gd. Sloped ramps, piers and rails use the atlas.
vec4 guia_soffit(vec4 distant, vec3 world, vec3 ray, float night, float footprint) {
	vec2 deck = world.x > .5*(guia_crossings.x+guia_crossings.z)
		? guia_crossings.xy : guia_crossings.zw;
	vec2 origin = world.xz-vec2(deck.x,guia_span.x);
	float height = deck.y-world.y;
	if (abs(origin.x) > 30. || abs(origin.y) > 20. || height < 0. || ray.y <= .13) {
		return distant;
	}
	float t = height/ray.y;
	vec2 u = normalize(vec2(guia_span.y,1.));
	vec2 v = vec2(-u.y,u.x);
	vec2 q = origin+ray.xz*t;
	float lengthwise = abs(dot(q,u));
	float across = abs(dot(q,v));
	float edge = .5*guia_span.z;
	float filter_m = clamp(footprint*t*.43,.038,.32);
	float slab = 1.-smoothstep(edge-.345-filter_m,edge-.345+filter_m,across);
	float reach = (1.-smoothstep(guia_span.w-.56,guia_span.w,lengthwise))
		* (1.-smoothstep(24.,29.,t));
	// Twin longitudinal webs sit 23 cm beneath the slab. Reproject the
	// lower faces separately so the two edges separate at grazing angles.
	float web_x = abs(dot(q-ray.xz*(.23/ray.y),v));
	float web = 1.-smoothstep(.18-filter_m,.18+filter_m,abs(web_x-edge+.88));
	vec3 base = mix(vec3(.23,.225,.205),vec3(.045,.049,.068),night);
	base *= (.64+.45*smoothstep(.2,edge,across))*(1.-.52*web);
	// Three pairs of 1.36 by .19 metre recessed fittings per span.
	vec2 lamp = q-ray.xz*(.075/ray.y);
	float station = min(1.,floor(abs(dot(lamp,u))*1.5/guia_span.w+.5));
	vec2 dist = abs(vec2(abs(dot(lamp,v))-edge+.47,abs(dot(lamp,u))-station*guia_span.w/1.5));
	vec2 half_size = vec2(.095,.68);
	vec2 coverage = 1.-smoothstep(half_size-filter_m,half_size+filter_m,dist);
	float light = coverage.x*coverage.y*min(1.,.13/filter_m);
	base += vec3(1.,.89,.68)*light*(.20+1.48*night);
	return mix(distant,vec4(base,1.),reach*max(web,slab));
}

uniform vec4 guia_gate = vec4(0.);
uniform mat4 guia_gate_local;

// Distance from an antialiased rectangular silhouette in metres.
float guia_panel(vec2 point, vec2 half_size, float radius) {
	vec2 edge = abs(point)-half_size;
	return 1.-smoothstep(-radius,radius,max(edge.x,edge.y));
}

// The support is wider than the start signal. Keep its crossbar and
// uprights in the reflection without baking either route into the other.
vec4 guia_banner(vec4 far_hit, vec3 world, vec3 ray, float night, float footprint) {
	vec3 local = (guia_gate_local*vec4(world,1.)).xyz;
	vec3 direction = mat3(guia_gate_local)*ray;
	if (abs(direction.z) < .025) {
		return far_hit;
	}
	bool signal_box = guia_gate.z < .5;
	float depth = signal_box ? .26 : .13;
	float t = (sign(local.z)*depth-local.z)/direction.z;
	if (t <= 0. || t >= 22.) {
		return far_hit;
	}
	vec2 hit = local.xy + t*direction.xy;
	float radius = clamp(footprint*t*.52,.034,.34);
	float face = guia_panel(hit,guia_gate.xy,radius);
	vec3 steel = vec3(.085,.096,.124);
	vec3 ink = steel;
	float beam_y = signal_box ? .68 : guia_gate.y+.15;
	float beam_h = signal_box ? .16 : .06;
	float frame = guia_panel(hit-vec2(0.,beam_y),vec2(guia_gate.w+.15,beam_h),radius);
	vec2 post = vec2(abs(hit.x)-guia_gate.w,hit.y-beam_y+3.5);
	frame = max(frame,guia_panel(post,vec2(.15,3.5),radius));
	if (signal_box) {
		float trim = guia_panel(hit-vec2(0.,.58),vec2(guia_gate.x,.035),radius);
		ink = mix(vec3(.046,.062,.081),vec3(.75,.46,.065),trim*min(1.,.062/radius));
	} else {
		bool finish = guia_gate.z > 1.5;
		vec2 plate = finish ? vec2(3.2,.45) : vec2(2.7,.35);
		float signboard = guia_panel(hit-vec2(0.,guia_gate.y+.2+plate.y),plate,radius);
		frame = max(frame,signboard);
		if (finish) {
			vec2 uv = vec2(hit.x,-hit.y)/guia_gate.xy*.5+.5;
			vec2 cells = floor(uv*vec2(22.,2.));
			float check = mod(cells.x+cells.y,2.);
			float stripe = smoothstep(.835,.845,uv.y);
			ink = vec3(.085+.49*mix(max(stripe,check),.5,smoothstep(.05,.22,radius)));
		} else {
			ink = vec3(.073,.29,.61);
			steel = mix(steel,ink*.56,signboard);
		}
	}
	float opaque = max(frame,face)*(1.-smoothstep(18.,22.,t));
	vec3 colour = mix(steel,ink,face)*(1.-.58*night);
	return mix(far_hit,vec4(colour,1.),opaque);
}
