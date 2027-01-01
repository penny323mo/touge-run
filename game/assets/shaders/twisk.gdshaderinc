// Filtered relief in metres. RG holds horizontal normal components, B stores
// visibility for the canopy and cavity-weighted reflectance for the stone.
uniform sampler2D woodland : filter_linear_mipmap, repeat_enable;
uniform sampler2D bedrock : filter_linear_mipmap, repeat_enable;

float twisk_fence(vec2 metres) {
	// Keep mesh on the upper batter only. Wires disappear before their
	// projected spacing is subpixel. Distant netting reads as a light patina.
	vec2 wire = vec2(metres.x + metres.y, metres.x - metres.y)*7.7;
	vec2 footprint = max(fwidth(wire),vec2(.001));
	vec2 line = abs(fract(wire)-.5);
	vec2 thread = (1.-smoothstep(vec2(.016),.02+footprint,line))*.055/(.055+footprint);
	return max(thread.x,thread.y)*(1.-smoothstep(.35,.92,max(footprint.x,footprint.y)));
}

vec3 twisk_slope(vec3 point, vec3 tint, vec2 cut, float distance_m, float broad, float micro,
		vec3 turf, vec3 soil, inout vec3 normal) {
	// Separate projections retain vein and fissure scale even when an
	// embankment faces directly along one of the horizontal map axes.
	vec3 weights = normal*normal;
	weights *= weights;
	weights /= max(.0001,weights.x+weights.y+weights.z);
	vec2 face = vec2(dot(point.xz,vec2(.815,-.58)),-point.y);
	float wire = twisk_fence(face);
	vec2 across = vec2(point.z,-point.y);
	vec2 along = vec2(point.x,-point.y);
	vec3 a = texture(bedrock,across*.186).rgb;
	vec3 b = texture(bedrock,along*.191).rgb;
	vec3 c = texture(bedrock,point.xz*.203).rgb;
	vec3 rock_sample = a*weights.x + b*weights.z + c*weights.y;
	vec3 fracture = texture(bedrock,face*.115+vec2(.35,.25)).rgb;
	float crag = mix(rock_sample.b,fracture.b,cut.x*.39);
	// The relief was generated as individual crowns with smaller sprays.
	// Project from above and let altitude thin the canopy at the high ridges.
	vec3 trees = texture(woodland,point.xz/128.).rgb;
	vec3 brush = texture(woodland,mat2(vec2(.83,.56),vec2(-.56,.83))*point.xz/35.).rgb;
	float far_field = smoothstep(21.,100.,distance_m);
	float leaf = dot(turf,vec3(.27,.62,.11));
	float faces = 1.-smoothstep(.53,.82,normal.y);
	float dry = smoothstep(505.,942.,point.y);
	float growth = clamp(.50*trees.b + .34*brush.b + .16*broad,.0,1.);
	float rough = smoothstep(.31,.73,.62*brush.b+.28*rock_sample.b+.1*micro);
	float exposed = max(smoothstep(.16,.88,cut.x-.32*(rough-.5)),faces*(.63-.49*rough));
	float ground = .247+.44*leaf+.263*brush.b+.042*micro+.064*growth;
	vec3 earth = tint*vec3(.90,.82,1.014)*(ground+.268*soil);
	vec3 remote = mix(vec3(.084,.132,.082),vec3(.178,.172,.093),dry);
	remote *= .366+.792*trees.b+.214*brush.b+.076*broad;
	remote += vec3(.003,.011,.015)*(1.-rough);
	vec3 grove = mix(earth,remote,far_field*.83);
	vec3 stone = mix(vec3(.247,.266,.283),vec3(.361,.295,.234),.14+.63*growth);
	stone *= (.045+1.69*crag)*(.78+.31*rough+.117*broad);
	stone = mix(stone,grove*vec3(.78,.94,.79),cut.x*.57*smoothstep(.71,.995,rough));
	stone = mix(stone,vec3(.16,.37,.325)*(.52+crag),cut.y*(.138+.52*wire));
	// Only perturb within the slope's tangent plane, never once per face.
	vec3 facet = weights.x*vec3(0.,a.g-.5,a.r-.5) +
			     weights.z*vec3(b.r-.5,b.g-.5,0.) + weights.y*vec3(c.r-.5,0.,c.g-.5);
	vec2 edge = mix(brush,trees,far_field).rg-.5;
	vec3 fronds = vec3(edge.x,0.,edge.y)*mix(.352,.726,far_field);
	vec3 bump = mix(fronds,facet*1.60,exposed);
	normal = normalize(normal + bump - normal*dot(normal,bump));
	return mix(grove,stone,exposed*(1.-.78*far_field));
}
