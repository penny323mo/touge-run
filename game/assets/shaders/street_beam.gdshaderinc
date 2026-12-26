// City courses are level. A round 43-degree spot is useful on the road
// but should not light a fourth-floor balcony like a searchlight. Apply
// an angular dipped-beam cutoff to the light reaching vertical buildings.
// Directional shadows and light coming from above the receiver stay intact.
void light() {
	float nl = max(0.0, dot(NORMAL, LIGHT));
	float response = 1.0;
	if (!LIGHT_IS_DIRECTIONAL) {
		float slope = dot(LIGHT, VIEW_MATRIX[1].xyz);
		response = .006 + .32*smoothstep(-.045,.025,slope) + .674*smoothstep(.085,.53,slope);
	}
	vec3 energy = LIGHT_COLOR * (response * ATTENUATION * nl / PI);
	DIFFUSE_LIGHT += energy;
	// A broad reflection on stone, a narrower glint on window edges.
	vec3 half_way = normalize(LIGHT+VIEW);
	float gloss = 1.0-ROUGHNESS;
	float ndh = max(0.0,dot(NORMAL,half_way));
	float lobes = 1.0/(1.0+(18.0+188.0*gloss)*(1.0-ndh));
	SPECULAR_LIGHT += energy * (.032 + gloss*gloss*.71) * lobes*lobes;
}
