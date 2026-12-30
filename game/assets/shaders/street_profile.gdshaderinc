// Same surveyed height field on the bonnet, rear window, metal and water.
// R contains absolute roof Y. Only the hillside survey encodes ground
// elevation in B. Flat districts store the distance from the road instead.
uniform bool street_relief = false;
uniform sampler2D street_roofs : filter_linear, repeat_disable;
uniform vec4 street_uv = vec4(0.0);

vec2 parcel_uv(vec2 position) {
	return (position - street_uv.xy) * street_uv.zw;
}

// Return the fraction of sky and trees, a local wall index and the distance
// of the first facade. No screen copy, reflected camera or viewport readback.
vec4 street_view(vec3 point, vec3 ray, out float datum) {
	datum = 0.0;
	vec4 scene = vec4(1.0, 0.0, 0.0, 0.0);
	vec2 origin = parcel_uv(point.xz);
	// Traverse ground metres, not metres along the tilted ray. Previously
	// the same building jumped between depth planes on a curved window.
	float planar = max(0.05, length(ray.xz));
	vec2 step_uv = (ray.xz / planar) * street_uv.zw;
	float previous = 0.0;
	for (int i = 0; i < 6; i++) {
		float dist = i == 0 ? 6.5 : (i == 1 ? 10.0 : (i == 2 ? 14.0 : (i == 3 ? 21.0 : (i == 4 ? 34.0 : 55.0))));
		vec4 parcel = textureLod(street_roofs, origin + step_uv * dist, 0.0);
		float t = (dist - (dist - previous) * 0.39) / planar;
		float height = max(0.5, point.y + t * ray.y);
		float ground = street_relief ? parcel.b*127.5 : 0.0;
		float weight = smoothstep(-1.0, 1.75, parcel.r * 200.0 - height) * smoothstep(0.0, 0.027, parcel.r) * scene.x;
		datum += ground * weight;
		scene.y += weight * parcel.g;
		scene.z += weight * t;
		scene.w = max(scene.w, parcel.a * scene.x * (1.0 - smoothstep(2.0, 7.5, height-ground)));
		scene.x -= weight;
		previous = dist;
	}
	scene.yz /= max(0.02, 1.0 - scene.x);
	datum /= max(0.02, 1.0 - scene.x);
	return scene;
}

// The building ID in the map is derived from the actual facade tint.
// Reflect broad material changes instead of drawing a second grid of lights.
vec3 street_return(vec4 district, vec3 hit, float evening, float sunward) {
	vec3 wall = mix(vec3(0.18, 0.265, 0.36), vec3(0.47, 0.37, 0.266), smoothstep(0.27, 0.66, district.y));
	float rise = smoothstep(1.8, 26.0, hit.y);
	float slab = 1.0 - smoothstep(0.28, 1.05, abs(hit.y - 5.1));
	float glass = smoothstep(20.0, 50.0, hit.y) * (0.28 + 0.48 * district.y);
	wall = mix(wall, vec3(0.26, 0.40, 0.59), glass);
	wall *= 0.31 + 0.65 * rise + 0.36 * slab;
	vec3 upper = mix(vec3(0.16, 0.25, 0.40), vec3(0.68, 0.388, 0.159), district.y);
	wall += (0.32 * rise + 0.295 * slab) * upper * evening;
	wall += vec3(0.52, 0.36, 0.225) * sunward * rise * (1.0 - evening * 0.5);
	if (street_relief) {
		// Resolve horizontal shop head / floor bands only while the
		// projected patch spans less than a storey. Keep the long rough
		// reflection on wet tarmac and a sharper profile on glass.
		float footprint = max(fwidth(hit.y),.04);
		float level = abs(fract((hit.y-1.35)/3.74)-.5);
		float recess = 1.-smoothstep(.12,.28+.07*footprint,level);
		float detail = (1.0-smoothstep(.32,2.15,footprint)) * smoothstep(2.8,7.0,hit.y);
		wall *= 1.0 + detail*(.46*recess-.29);
		wall += vec3(.18,.12,.055)*evening*detail*recess;
	}
	return mix(wall, vec3(0.052, 0.105, 0.076), district.w);
}
